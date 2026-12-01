#!/usr/bin/env python3
"""Build any academy lab or project in Cisco Modeling Labs (CML 2.x) from its lab.yaml.

CML imports a lab topology file (YAML) that already contains every device's
day-0 configuration, so devices boot pre-configured: no console automation needed.

Sub-commands
  plan    Offline. Show the CML node definitions, interfaces and links a lab needs,
          and whether it fits the 5-node limit of CML-Free.
  export  Write a CML topology file (<lab-id>.cml.yaml) to import in the CML UI
          (Dashboard -> Import). Secrets stay as CHANGE_ME_LAB_ONLY unless you pass --secret-env.
  import  Upload the topology to a CML server through the REST API and optionally start it.

Profiles
  standard  IOSv, IOSvL2, Catalyst 8000V ... (CML Personal / Enterprise reference images)
  free      CML-Free: routers become IOL and switches IOL-L2; the tool renames interfaces in
            the topology AND in the configs (GigabitEthernet0/N -> EthernetX/Y). Node definition
            IDs for the free images are configurable (tools/cml-node-definitions.yaml) and are
            checked against the server before importing.

Examples
  python3 tools/cml_lab.py plan --all --profile free
  python3 tools/cml_lab.py export ccna/06-vlans-and-trunking/labs/ccna-lab-06-01-vlans-trunking --configs initial
  python3 tools/cml_lab.py import projects/06-bgp-multihomed-enterprise --server https://cml.lab --user admin --start
"""
from __future__ import annotations

import argparse
import getpass
import json
import logging
import os
import re
import ssl
import sys
import urllib.error
import urllib.parse
import urllib.request
from dataclasses import dataclass
from pathlib import Path

import yaml

sys.path.insert(0, str(Path(__file__).resolve().parent))
import gns3_lab as g  # noqa: E402  (shared lab.yaml classification and interface mapping)

LOG = logging.getLogger("cml_lab")
DEFAULT_DEFS = Path(__file__).with_name("cml-node-definitions.yaml")
TOPOLOGY_VERSION = "0.1.0"   # schema version of the CML 2.x topology files published by CiscoDevNet
NO_LICENSE_COST = {"unmanaged_switch", "external_connector"}


@dataclass
class CmlNode:
    name: str
    node_definition: str
    labels: dict[int, str]          # slot -> interface label
    loopback: bool
    configuration: str
    x: int
    y: int
    gns3_cls: str


def load_definitions(path: Path = DEFAULT_DEFS) -> dict:
    return yaml.safe_load(path.read_text(encoding="utf-8"))


def iface_label(scheme: str, slot: int) -> str:
    if scheme == "iosv":
        return f"GigabitEthernet0/{slot}"
    if scheme == "iosvl2":
        return f"GigabitEthernet{slot // 4}/{slot % 4}"
    if scheme == "iosxe":
        return f"GigabitEthernet{slot + 1}"
    if scheme == "cat9kv":
        return "GigabitEthernet0/0" if slot == 0 else f"GigabitEthernet1/0/{slot}"
    if scheme == "iol":
        return f"Ethernet{slot // 4}/{slot % 4}"
    if scheme == "switch":
        return f"port{slot}"
    if scheme == "connector":
        return "port"
    if scheme == "eth":
        return f"eth{slot}"
    raise ValueError(f"unknown label scheme {scheme}")


IFACE_RE = {
    # GigabitEthernetA/P (IOSv, IOSvL2)
    "iosv": re.compile(r"\b(?:GigabitEthernet|Gi)\s?(\d+)/(\d+)(?![/\d])"),
    "iosvl2": re.compile(r"\b(?:GigabitEthernet|Gi)\s?(\d+)/(\d+)(?![/\d])"),
    # GigabitEthernetN (Catalyst 8000V / CSR1000v)
    "iosxe": re.compile(r"\b(?:GigabitEthernet|Gi)\s?(\d+)(?![/\d])"),
    # GigabitEthernet1/0/N (Cat9000v)
    "cat9kv": re.compile(r"\b(?:GigabitEthernet|Gi)\s?1/0/(\d+)(?![/\d])"),
}


def rename_interfaces_for_iol(config: str, source_scheme: str) -> str:
    """Rewrite interface names in a config to IOL EthernetX/Y names (same slot numbering as the topology)."""
    def slot_of(m: re.Match) -> int:
        nums = [int(x) for x in m.groups()]
        if source_scheme == "iosv":
            return nums[1]
        if source_scheme == "iosvl2":
            return nums[0] * 4 + nums[1]
        if source_scheme == "iosxe":
            return nums[0] - 1
        return nums[0]                      # cat9kv: Gi1/0/N is slot N

    return IFACE_RE[source_scheme].sub(lambda m: f"Ethernet{slot_of(m) // 4}/{slot_of(m) % 4}", config)


def build_cml_nodes(plan: g.LabPlan, defs: dict, profile: str, configs_secret: str | None) -> tuple[list[CmlNode], list[str]]:
    prof = defs["profiles"][profile]
    nodes: list[CmlNode] = []
    notes: list[str] = []
    for npl in plan.nodes.values():
        if npl.skip_reason or npl.cls == "?":
            continue
        cls = npl.cls
        if cls == "ethernet-switch":
            vlans = {p["vlan"] for p in npl.switch_ports.values() if p["type"] == "access"}
            trunked = any(p["type"] == "dot1q" for p in npl.switch_ports.values())
            if len(vlans) > 1 or trunked:
                cls = "vlan-switch"      # needs real VLANs: use an L2 switch image with a generated config
                notes.append(f"{npl.name}: multi-VLAN virtual switch modelled as {prof['vlan-switch']['node_definition']} "
                             "with an auto-generated VLAN config")
        entry = prof[cls]
        used_slots = sorted({a for a, _ in npl.iface_map.values()} if cls not in ("ethernet-switch", "vlan-switch")
                            else {p for _, p in npl.iface_map.values()})
        labels = {s: iface_label(entry["labels"], s) for s in range(0, (max(used_slots) + 1) if used_slots else 1)}
        if entry["labels"] == "connector":
            labels = {0: "port"}
        config = ""
        if cls == "vlan-switch":
            config = vlan_switch_config(npl, entry["labels"])
        elif npl.config is not None:
            config = npl.config.read_text(encoding="utf-8")
            if entry.get("rename_from"):
                config = rename_interfaces_for_iol(config, entry["rename_from"])
            if configs_secret:
                config = config.replace(g.PLACEHOLDER, configs_secret)
        elif entry.get("default_config"):
            config = entry["default_config"].replace("{name}", npl.name)
        nodes.append(CmlNode(npl.name, entry["node_definition"], labels, bool(entry.get("loopback")),
                             config, npl.x, npl.y, cls))
    return nodes, notes


def vlan_switch_config(npl: g.NodePlan, scheme: str) -> str:
    lines = [f"hostname {npl.name}", "!", "vtp mode transparent", "!"]
    vlans = sorted({p["vlan"] for p in npl.switch_ports.values() if p["vlan"] != 1})
    for v in vlans:
        lines += [f"vlan {v}", f" name VLAN{v}"]
    lines.append("!")
    for port, p in sorted(npl.switch_ports.items()):
        lines.append(f"interface {iface_label(scheme, port)}")
        if p["type"] == "dot1q":
            if scheme in ("iosvl2", "iol"):
                lines.append(" switchport trunk encapsulation dot1q")
            lines.append(" switchport mode trunk")
        else:
            lines += [" switchport mode access", f" switchport access vlan {p['vlan']}"]
        lines += [" no shutdown", "!"]
    lines.append("end")
    return "\n".join(lines) + "\n"


def topology(plan: g.LabPlan, defs: dict, profile: str, secret: str | None = None) -> tuple[dict, list[str]]:
    """Return the CML topology document for a lab plan."""
    cml_nodes, notes = build_cml_nodes(plan, defs, profile, secret)
    node_ids: dict[str, str] = {}
    iface_ids: dict[tuple[str, int], str] = {}
    nodes_out = []
    for idx, n in enumerate(cml_nodes):
        nid = f"n{idx}"
        node_ids[n.name] = nid
        ifaces = []
        counter = 0
        if n.loopback:
            ifaces.append({"id": "i0", "label": "Loopback0", "type": "loopback"})
            counter = 1
        for slot in sorted(n.labels):
            iid = f"i{counter}"
            counter += 1
            iface_ids[(n.name, slot)] = iid
            ifaces.append({"id": iid, "label": n.labels[slot], "slot": slot, "type": "physical"})
        nodes_out.append({
            # null resources = use the node definition's defaults
            "boot_disk_size": None, "configuration": n.configuration, "cpu_limit": None, "cpus": None,
            "data_volume": None, "hide_links": False, "id": nid, "label": n.name,
            "node_definition": n.node_definition, "ram": None, "tags": [], "x": n.x, "y": n.y,
            "interfaces": ifaces,
        })
    links_out = []
    for i, (a, b) in enumerate(plan.links):
        ends = []
        for ep in (a, b):
            npl = plan.nodes[ep.node]
            slot = ep.port if npl.cls == "ethernet-switch" else ep.adapter
            if (ep.node, slot) not in iface_ids:     # external connector has a single port
                slot = 0
            ends.append((ep.node, slot))
        (na, sa), (nb, sb) = ends
        la = next(n for n in cml_nodes if n.name == na).labels.get(sa, "port")
        lb = next(n for n in cml_nodes if n.name == nb).labels.get(sb, "port")
        links_out.append({"id": f"l{i}", "n1": node_ids[na], "n2": node_ids[nb],
                          "i1": iface_ids[(na, sa)], "i2": iface_ids[(nb, sb)],
                          "label": f"{na}-{la}<->{nb}-{lb}"})
    doc = {
        "lab": {"description": f"{plan.title} - generated from lab.yaml by tools/cml_lab.py",
                "notes": "Static review only: not executed on CML by the academy. Replace CHANGE_ME_LAB_ONLY.",
                "title": plan.lab_id, "version": TOPOLOGY_VERSION},
        "nodes": nodes_out,
        "links": links_out,
    }
    return doc, notes


def licensed_node_count(doc: dict) -> int:
    return sum(1 for n in doc["nodes"] if n["node_definition"] not in NO_LICENSE_COST)


class LiteralDumper(yaml.SafeDumper):
    pass


def _str_presenter(dumper, data):
    if "\n" in data:
        return dumper.represent_scalar("tag:yaml.org,2002:str", data, style="|")
    return dumper.represent_scalar("tag:yaml.org,2002:str", data)


LiteralDumper.add_representer(str, _str_presenter)


def dump(doc: dict) -> str:
    return yaml.dump(doc, Dumper=LiteralDumper, sort_keys=False, default_flow_style=False, width=1000)


# --------------------------------------------------------------------------- REST
class CMLError(Exception):
    pass


class CMLClient:
    """Minimal CML 2.x REST client (endpoints as used by the official virl2_client library)."""

    def __init__(self, server: str, verify_tls: bool = True, timeout: float = 60.0):
        if not server.startswith(("http://", "https://")):
            raise CMLError(f"CML server URL must be http(s)://, got {server}")
        self.base = server.rstrip("/") + "/api/v0/"
        self.timeout = timeout
        ctx = ssl.create_default_context()
        if not verify_tls:
            LOG.warning("TLS certificate verification disabled (--insecure): use only with a lab CML server")
            ctx.check_hostname = False
            ctx.verify_mode = ssl.CERT_NONE
        self.opener = urllib.request.build_opener(urllib.request.ProxyHandler({}), urllib.request.HTTPSHandler(context=ctx))
        self.token: str | None = None

    def request(self, method: str, path: str, body: bytes | None = None, content_type: str = "application/json",
                params: dict | None = None):
        url = self.base + path + (("?" + urllib.parse.urlencode(params)) if params else "")
        req = urllib.request.Request(url, data=body, method=method)  # noqa: S310 - scheme checked in __init__
        req.add_header("Content-Type", content_type)
        if self.token:
            req.add_header("Authorization", f"Bearer {self.token}")
        try:
            with self.opener.open(req, timeout=self.timeout) as resp:  # noqa: S310
                raw = resp.read()
        except urllib.error.HTTPError as exc:
            raise CMLError(f"{method} {path} -> HTTP {exc.code}: {exc.read().decode(errors='replace')[:300]}") from None
        except urllib.error.URLError as exc:
            raise CMLError(f"cannot reach CML at {self.base}: {exc.reason}") from None
        return json.loads(raw) if raw else None

    def login(self, user: str, password: str) -> None:
        self.token = self.request("POST", "authenticate", json.dumps({"username": user, "password": password}).encode())

    def node_definition_ids(self) -> set[str]:
        return {d["id"] for d in self.request("GET", "node_definitions")}

    def import_topology(self, text: str, title: str) -> str:
        result = self.request("POST", "import", text.encode(), "application/x-yaml", params={"title": title})
        return result["id"]

    def start(self, lab_id: str) -> None:
        self.request("PUT", f"labs/{lab_id}/start")


# --------------------------------------------------------------------------- CLI
def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--definitions", type=Path, default=DEFAULT_DEFS)
    sub = parser.add_subparsers(dest="cmd", required=True)
    for name in ("plan", "export", "import"):
        p = sub.add_parser(name)
        p.add_argument("lab", nargs="?")
        p.add_argument("--profile", choices=["standard", "free"], default="standard")
        p.add_argument("--configs", choices=["initial", "final", "none"], default="initial")
        if name != "import":
            p.add_argument("--all", action="store_true")
        if name == "export":
            p.add_argument("-o", "--output", type=Path, default=Path("cml-export"))
            p.add_argument("--secret-env", metavar="VAR",
                           help="replace CHANGE_ME_LAB_ONLY with the value of this environment variable")
        if name == "import":
            p.add_argument("--server", default=os.environ.get("CML_SERVER"))
            p.add_argument("--user", default=os.environ.get("CML_USER", "admin"))
            p.add_argument("--insecure", action="store_true", help="skip TLS verification (self-signed lab CML)")
            p.add_argument("--start", action="store_true")
    args = parser.parse_args(argv)
    logging.basicConfig(level=logging.INFO, format="%(levelname)s %(message)s")
    mapping = g.load_mapping()
    defs = load_definitions(args.definitions)

    dirs = g.all_lab_dirs() if getattr(args, "all", False) else [Path(args.lab)] if args.lab else None
    if not dirs:
        raise SystemExit("give a lab directory or --all")

    if args.cmd == "import":
        if not args.server:
            raise SystemExit("--server (or $CML_SERVER) is required")
        password = os.environ.get("CML_PASSWORD") or getpass.getpass(f"CML password for {args.user}: ")
        secret = os.environ.get("LAB_SECRET") or getpass.getpass("Lab secret to use instead of CHANGE_ME_LAB_ONLY: ")
        plan = g.build_plan(dirs[0], mapping, args.configs)
        if not plan.ok:
            g.print_plan(plan, mapping)
            return 1
        doc, notes = topology(plan, defs, args.profile, secret)
        for n in notes:
            LOG.info("%s", n)
        try:
            client = CMLClient(args.server, verify_tls=not args.insecure)
            client.login(args.user, password)
            available = client.node_definition_ids()
            missing = sorted({n["node_definition"] for n in doc["nodes"]} - available)
            if missing:
                LOG.error("node definitions missing on this CML server: %s", ", ".join(missing))
                LOG.error("install the images, or edit tools/cml-node-definitions.yaml to match your server's IDs")
                return 1
            if args.profile == "free" and licensed_node_count(doc) > defs["free_node_limit"]:
                LOG.warning("lab has %d nodes; CML-Free starts at most %d at a time", licensed_node_count(doc),
                            defs["free_node_limit"])
            lab_id = client.import_topology(dump(doc), plan.lab_id)
            LOG.info("imported as lab %s", lab_id)
            if args.start:
                client.start(lab_id)
                LOG.info("lab started")
        except CMLError as exc:
            LOG.error("%s", exc)
            return 1
        return 0

    bad = 0
    fits = 0
    secret = os.environ.get(args.secret_env) if getattr(args, "secret_env", None) else None
    if getattr(args, "secret_env", None) and not secret:
        raise SystemExit(f"environment variable {args.secret_env} is empty")
    for d in dirs:
        plan = g.build_plan(d, mapping, args.configs)
        if not plan.ok:
            bad += 1
            g.print_plan(plan, mapping, verbose=False)
            continue
        doc, notes = topology(plan, defs, args.profile, secret)
        count = licensed_node_count(doc)
        fits += count <= defs["free_node_limit"]
        if args.cmd == "plan":
            free = "fits CML-Free" if count <= defs["free_node_limit"] else f"needs {count} nodes (> CML-Free limit)"
            print(f"[OK] {plan.lab_id}: {len(doc['nodes'])} nodes, {len(doc['links'])} links, {free}")
            if not getattr(args, "all", False):
                for n in doc["nodes"]:
                    ifs = ", ".join(i["label"] for i in n["interfaces"] if i["type"] == "physical")
                    print(f"     - {n['label']:<14} {n['node_definition']:<20} {ifs}")
                for note in notes:
                    print(f"     note: {note}")
        else:
            args.output.mkdir(parents=True, exist_ok=True)
            out = args.output / f"{plan.lab_id}.cml.yaml"
            out.write_text(dump(doc), encoding="utf-8")
            print(f"wrote {out}")
    print(f"[cml] {'FAILED' if bad else 'OK'}: {len(dirs)} lab(s), {fits} fit the CML-Free node limit, {bad} with errors")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
