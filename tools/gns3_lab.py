#!/usr/bin/env python3
"""Build any academy lab or project in GNS3 from its lab.yaml.

Sub-commands
  plan   Offline. Resolve every node to a GNS3 template class and every cable to
         GNS3 adapter/port numbers. Nothing is contacted. `plan --all` checks
         every lab in the repository (used in CI).
  build  Create the project on a GNS3 server (REST API v2): nodes, adapters,
         switch ports and links. Optionally start the nodes and push configs.
  push   Push configs to the nodes of a project that already exists
         (e.g. after the devices finished booting).

Configs are pushed over each node's telnet console: the script answers the IOS
setup dialog, enters configuration mode and pastes the lab's config line by line.
Every CHANGE_ME_LAB_ONLY placeholder is replaced in memory with a lab secret read
from $LAB_SECRET or prompted for; it is never written to disk.

Requirements: Python 3.10+, PyYAML, a GNS3 2.2 server with the templates for the
images the lab uses (see tools/gns3-templates.yaml and docs/lab-platforms/gns3.md).

Examples
  python3 tools/gns3_lab.py plan ccna/06-vlans-and-trunking/labs/ccna-lab-06-01-vlans-trunking
  python3 tools/gns3_lab.py plan --all
  python3 tools/gns3_lab.py build ccna/06-vlans-and-trunking/labs/ccna-lab-06-01-vlans-trunking \\
          --server http://192.168.56.10:80 --start --push-configs --configs initial
  python3 tools/gns3_lab.py push projects/02-medium-enterprise-network --server http://localhost:3080
"""
from __future__ import annotations

import argparse
import base64
import getpass
import json
import logging
import os
import re
import socket
import sys
import time
import urllib.error
import urllib.request
from dataclasses import dataclass, field
from pathlib import Path
from urllib.parse import urlparse

import yaml

LOG = logging.getLogger("gns3_lab")
REPO_ROOT = Path(__file__).resolve().parent.parent
DEFAULT_MAPPING = Path(__file__).with_name("gns3-templates.yaml")
PLACEHOLDER = "CHANGE_ME_LAB_ONLY"

LOGICAL_IF = re.compile(r"^(tunnel|loopback|vlan(?=\d)|port-channel|po\d|nvi|bdi|null|virtual-template)", re.I)
WIRELESS_IF = re.compile(r"^(radio|wlan|wifi|wl\d)", re.I)


class PlanError(Exception):
    """Raised when a lab cannot be mapped to GNS3."""


# --------------------------------------------------------------------------- model
@dataclass
class NodePlan:
    name: str
    cls: str
    node_type: str
    x: int = 0
    y: int = 0
    adapters_needed: int = 0
    switch_ports: dict[int, dict] = field(default_factory=dict)
    iface_map: dict[str, tuple[int, int]] = field(default_factory=dict)
    config: Path | None = None
    skip_reason: str = ""


@dataclass
class Endpoint:
    node: str
    iface: str
    adapter: int
    port: int


@dataclass
class LabPlan:
    lab_dir: Path
    lab_id: str
    title: str
    nodes: dict[str, NodePlan]
    links: list[tuple[Endpoint, Endpoint]]
    skipped_links: list[tuple[str, str, str]]
    errors: list[str]
    warnings: list[str]

    @property
    def ok(self) -> bool:
        return not self.errors


# --------------------------------------------------------------------------- mapping
def load_mapping(path: Path = DEFAULT_MAPPING) -> dict:
    data = yaml.safe_load(path.read_text(encoding="utf-8"))
    for rule in data["rules"]:
        rule["_re"] = re.compile(rule["match"], re.I) if rule.get("match") else None
    return data


def classify(node: dict, mapping: dict) -> tuple[str | None, str]:
    text = " ".join(str(node.get(k, "")) for k in ("image", "os", "role", "name", "type"))
    for rule in mapping["rules"]:
        if rule.get("types") and node["type"] not in rule["types"]:
            continue
        if rule["_re"] is not None and not rule["_re"].search(text):
            continue
        return rule["class"], rule.get("reason", "")
    return None, ""


def _num(s: str) -> list[int]:
    return [int(x) for x in re.findall(r"\d+", s)]


def map_cisco_iface(naming: str, iface: str) -> tuple[int, int]:
    """Translate a Cisco interface name into a GNS3 (adapter, port) pair."""
    name = iface.strip().split(".")[0]  # subinterfaces share the physical port
    port_alias = re.match(r"^port\s*(\d+)$", name, re.I)
    if naming == "iosxe" and port_alias:  # WLC 2504 style "port1" = first data port = GigabitEthernet1
        return int(port_alias.group(1)) - 1, 0
    if not re.match(r"^(gi(gabitethernet)?|ethernet|e|fa(stethernet)?)\s*\d", name, re.I):
        raise PlanError(f"'{iface}' is not a physical Ethernet interface")
    n = _num(name)
    if naming == "iosv":            # GigabitEthernet0/N -> adapter N
        if len(n) != 2 or n[0] != 0:
            raise PlanError(f"IOSv interfaces are GigabitEthernet0/N, got '{iface}'")
        return n[1], 0
    if naming == "iosvl2":          # GigabitEthernetA/P -> adapter A*4+P (16 ports: 0/0..3/3)
        if len(n) != 2 or n[1] > 3:
            raise PlanError(f"IOSvL2 interfaces are GigabitEthernet0-3/0-3, got '{iface}'")
        return n[0] * 4 + n[1], 0
    if naming == "iosxe":           # GigabitEthernetN -> adapter N-1
        if len(n) != 1 or n[0] < 1:
            raise PlanError(f"IOS-XE virtual router interfaces are GigabitEthernetN (N>=1), got '{iface}'")
        return n[0] - 1, 0
    if naming == "cat9kv":          # Gi0/0 mgmt = adapter 0, Gi1/0/N = adapter N
        if n == [0, 0]:
            return 0, 0
        if len(n) == 3 and n[0] == 1 and n[1] == 0 and n[2] >= 1:
            return n[2], 0
        raise PlanError(f"Cat9000v interfaces are GigabitEthernet1/0/N or 0/0, got '{iface}'")
    raise PlanError(f"unknown naming scheme '{naming}'")


# Physical-port interface names per naming scheme, used to translate configs between images.
SLOT_RE = {
    "iosv": re.compile(r"\b(?:GigabitEthernet|Gi)\s?(\d+)/(\d+)(?![/\d])"),
    "iosvl2": re.compile(r"\b(?:GigabitEthernet|Gi)\s?(\d+)/(\d+)(?![/\d])"),
    "iosxe": re.compile(r"\b(?:GigabitEthernet|Gi)\s?(\d+)(?![/\d])"),
    "cat9kv": re.compile(r"\b(?:GigabitEthernet|Gi)\s?1/0/(\d+)(?![/\d])"),
}


def _slot(naming: str, nums: list[int]) -> int:
    if naming == "iosv":
        return nums[1]
    if naming == "iosvl2":
        return nums[0] * 4 + nums[1]
    if naming == "iosxe":
        return nums[0] - 1
    return nums[0]                       # cat9kv: Gi1/0/N is slot N


def slot_label(naming: str, slot: int) -> str:
    if naming == "iosv":
        return f"GigabitEthernet0/{slot}"
    if naming == "iosvl2":
        return f"GigabitEthernet{slot // 4}/{slot % 4}"
    if naming == "iosxe":
        return f"GigabitEthernet{slot + 1}"
    if naming in ("iou", "iol"):
        return f"Ethernet{slot // 4}/{slot % 4}"
    raise ValueError(f"no label scheme for {naming}")


def slot_port(naming: str, slot: int) -> tuple[int, int]:
    """GNS3 (adapter, port) of a physical slot for a naming scheme."""
    if naming == "iou":
        return slot // 4, slot % 4
    return slot, 0


def convert_interfaces(config: str, src: str, dst: str) -> str:
    """Rewrite physical interface names in a config from one image's naming to another's."""
    if src == dst or src not in SLOT_RE:
        return config
    return SLOT_RE[src].sub(lambda m: slot_label(dst, _slot(src, [int(x) for x in m.groups()])), config)


def _assign(plan: NodePlan, cdef: dict, iface: str) -> tuple[int, int]:
    """Return the (adapter, port) for an interface of a node, allocating if needed."""
    key = iface.strip()
    naming = cdef["naming"]
    numbered_port = re.match(r"^(?:port|e|eth|ethernet)\s*\d+$", key, re.I)
    if naming == "switch" and not numbered_port:
        # labels such as vlan100 / trunk / port can repeat: every use is a new switch port
        n = sum(1 for k in plan.iface_map if k == key or k.startswith(key + "#"))
        if n:
            key = f"{key}#{n}"
    if key in plan.iface_map:
        return plan.iface_map[key]
    used = set(plan.iface_map.values())
    if naming in ("iosv", "iosvl2", "iosxe", "cat9kv"):
        ap = map_cisco_iface(naming, key)
    elif naming == "vpcs":
        if not re.match(r"^(eth|e)?0$", key, re.I):
            raise PlanError(f"VPCS has a single interface eth0, got '{iface}'")
        ap = (0, 0)
    elif naming == "nat":
        ap = (0, 0)
    elif naming == "switch":
        m = re.match(r"^(?:port|e|eth|ethernet)\s*(\d+)$", key, re.I)
        if m:
            ap = (0, int(m.group(1)))
        else:  # vlanN, trunk, named uplinks -> next free port
            explicit = {p for (_, p) in used}
            port = 0
            while port in explicit or port in plan.switch_ports:
                port += 1
            ap = (0, port)
        label = key.split("#", 1)[0]
        vm = re.match(r"^vlan\s*(\d+)$", label, re.I)
        plan.switch_ports[ap[1]] = {
            "name": f"Ethernet{ap[1]}", "port_number": ap[1],
            "type": "dot1q" if label.lower() == "trunk" else "access",
            "vlan": int(vm.group(1)) if vm else 1, "ethertype": "0x8100",
        }
    elif naming == "sequential":
        m = re.match(r"^eth(\d+)$", key, re.I)
        if m:
            ap = (int(m.group(1)), 0)
        else:  # Windows/Linux NIC names (Ethernet, Mgmt, iSCSI-A, ens4...) in order of first use
            taken = {a for (a, _) in used}
            adapter = 0
            while adapter in taken:
                adapter += 1
            ap = (adapter, 0)
    else:
        raise PlanError(f"unknown naming scheme '{naming}'")
    if ap in used:
        other = next(k for k, v in plan.iface_map.items() if v == ap)
        raise PlanError(f"{plan.name}: '{iface}' and '{other}' map to the same GNS3 port {ap}")
    plan.iface_map[key] = ap
    return ap


TIER = {"nat": 0, "isp": 0, "cloud": 0, "router": 1, "firewall": 1, "wlc": 2,
        "multilayer-switch": 2, "switch": 3, "access-point": 4, "server": 5, "vm": 5, "workstation": 6}


def _layout(nodes: dict[str, NodePlan]) -> None:
    tiers: dict[int, list[NodePlan]] = {}
    for n in nodes.values():
        tier = 0 if n.cls == "nat" else TIER.get(n.node_type, 4)
        tiers.setdefault(tier, []).append(n)
    for row, tier in enumerate(sorted(tiers)):
        members = tiers[tier]
        for i, n in enumerate(members):
            n.x = int((i - (len(members) - 1) / 2) * 170)
            n.y = row * 130 - 300


def find_config(lab_dir: Path, node: dict, which: str) -> Path | None:
    """Locate the config to push for a node ('initial', 'final' or 'none')."""
    if which == "none":
        return None
    candidates = []
    if node.get("config"):
        candidates.append(lab_dir / node["config"])
    name = f"{node['name']}.cfg"
    if which == "initial":
        candidates = [lab_dir / "configs" / "initial" / name]
    else:
        candidates += [lab_dir / "configs" / "final" / name, lab_dir / "configs" / name]
    for c in candidates:
        if c.is_file() and c.suffix == ".cfg":
            return c
    return None


def build_plan(lab_dir: Path, mapping: dict, configs: str = "final") -> LabPlan:
    lab_dir = lab_dir.resolve()
    meta = yaml.safe_load((lab_dir / "lab.yaml").read_text(encoding="utf-8"))
    classes = mapping["classes"]
    plan = LabPlan(lab_dir, meta["id"], meta["title"], {}, [], [], [], [])
    for node in meta["nodes"]:
        cls, reason = classify(node, mapping)
        np_ = NodePlan(node["name"], cls or "?", node["type"])
        if cls is None:
            plan.errors.append(f"node {node['name']}: no GNS3 class matches image '{node.get('image', '')}'")
        elif cls == "skip":
            np_.skip_reason = reason
        elif classes[cls].get("console") == "ios":
            np_.config = find_config(lab_dir, node, configs)
        plan.nodes[node["name"]] = np_

    # An interface that appears in several links is a shared Layer 2 segment (e.g. one switch
    # port facing a hypervisor vSwitch with two VMs). GNS3 ports take exactly one cable, so the
    # segment becomes an extra GNS3 Ethernet switch that every member connects to.
    usage: dict[str, int] = {}
    for link in meta["links"]:
        for end in (link["a"], link["b"]):
            usage[end] = usage.get(end, 0) + 1
    # Repeated labels on a switch node ("vlan100" used by three VMs) are separate access ports.
    shared = {end for end, count in usage.items()
              if count > 1 and plan.nodes[end.split(":", 1)[0]].cls != "ethernet-switch"}
    raw_links: list[tuple[str, str]] = []
    segment_of: dict[str, str] = {}
    for end in sorted(shared):
        seg = "SEG-" + re.sub(r"[^A-Za-z0-9]+", "-", end).strip("-")
        segment_of[end] = seg
        plan.nodes[seg] = NodePlan(seg, "ethernet-switch", "switch")
        raw_links.append((end, f"{seg}:port0"))
        plan.warnings.append(f"{end} connects to {usage[end]} devices: added GNS3 switch {seg} for the shared segment")
    seg_port: dict[str, int] = {}
    for link in meta["links"]:
        a, b = link["a"], link["b"]
        if a in shared and b in shared:
            plan.errors.append(f"link {a} -- {b}: both ends are shared segments; model them as a switch node")
            continue
        if a in shared or b in shared:
            end, other = (a, b) if a in shared else (b, a)
            seg = segment_of[end]
            seg_port[seg] = seg_port.get(seg, 0) + 1
            raw_links.append((other, f"{seg}:port{seg_port[seg]}"))
        else:
            raw_links.append((a, b))

    for a, b in raw_links:
        (na, ia), (nb, ib) = a.split(":", 1), b.split(":", 1)
        if any(LOGICAL_IF.match(i) and plan.nodes[n].cls != "ethernet-switch" for n, i in ((na, ia), (nb, ib))):
            plan.skipped_links.append((a, b, "logical interface (tunnel/loopback/SVI) - no cable"))
            continue
        if any(WIRELESS_IF.match(i) for i in (ia, ib)):
            plan.skipped_links.append((a, b, "wireless association - not emulated"))
            continue
        if plan.nodes[na].skip_reason or plan.nodes[nb].skip_reason:
            plan.skipped_links.append((a, b, "endpoint not emulated"))
            continue
        try:
            eps = []
            for node_name, iface in ((na, ia), (nb, ib)):
                npl = plan.nodes[node_name]
                if npl.cls == "?":
                    raise PlanError(f"{node_name} is unresolved")
                adapter, port = _assign(npl, classes[npl.cls], iface)
                eps.append(Endpoint(node_name, iface, adapter, port))
            plan.links.append((eps[0], eps[1]))
        except PlanError as exc:
            plan.errors.append(f"link {a} -- {b}: {exc}")

    for npl in plan.nodes.values():
        if npl.cls in ("?", "skip"):
            continue
        cdef = classes[npl.cls]
        if npl.iface_map:
            npl.adapters_needed = max(a for a, _ in npl.iface_map.values()) + 1
        limit = cdef.get("max_adapters")
        if limit and npl.adapters_needed > limit:
            plan.errors.append(f"node {npl.name}: needs {npl.adapters_needed} adapters, class {npl.cls} allows {limit}")
        if cdef.get("max_ports") and len(npl.iface_map) > cdef["max_ports"]:
            plan.errors.append(f"node {npl.name}: {len(npl.iface_map)} links, {npl.cls} has {cdef['max_ports']} port(s)")
        if npl.config is None and cdef.get("console") == "ios" and configs != "none":
            plan.warnings.append(f"node {npl.name}: no {configs} config found - it will boot unconfigured")
    _layout(plan.nodes)
    return plan


def print_plan(plan: LabPlan, mapping: dict, verbose: bool = True) -> None:
    status = "OK" if plan.ok else "FAILED"
    print(f"[{status}] {plan.lab_id} - {plan.title}")
    if not verbose:
        for e in plan.errors:
            print(f"   ERROR {e}")
        return
    print("   Nodes:")
    for n in plan.nodes.values():
        if n.skip_reason:
            print(f"     - {n.name:<14} SKIPPED ({n.skip_reason})")
            continue
        extra = f"adapters>={n.adapters_needed}" if n.adapters_needed else ""
        cfg = f"config={n.config.relative_to(REPO_ROOT)}" if n.config else ""
        print(f"     - {n.name:<14} {n.cls:<15} {extra:<13} {cfg}")
    print("   Links (GNS3 adapter/port):")
    for a, b in plan.links:
        print(f"     - {a.node}:{a.iface} [{a.adapter}/{a.port}]  <->  {b.node}:{b.iface} [{b.adapter}/{b.port}]")
    for a, b, why in plan.skipped_links:
        print(f"     - SKIPPED {a} <-> {b}: {why}")
    for w in plan.warnings:
        print(f"   WARN  {w}")
    for e in plan.errors:
        print(f"   ERROR {e}")


def all_lab_dirs() -> list[Path]:
    return sorted(p.parent for p in REPO_ROOT.rglob("lab.yaml") if ".git" not in p.parts)


# --------------------------------------------------------------------------- GNS3 REST client
class GNS3Error(Exception):
    pass


class GNS3Client:
    """Minimal GNS3 v2 REST client (standard library only)."""

    def __init__(self, server: str, user: str | None = None, password: str | None = None,
                 use_proxy: bool = False, timeout: float = 30.0):
        self.base = server.rstrip("/") + "/v2"
        self.host = urlparse(server).hostname or "127.0.0.1"
        self.timeout = timeout
        handlers = [] if use_proxy else [urllib.request.ProxyHandler({})]
        self.opener = urllib.request.build_opener(*handlers)
        self.auth = None
        if user:
            token = base64.b64encode(f"{user}:{password or ''}".encode()).decode()
            self.auth = f"Basic {token}"

    def request(self, method: str, path: str, body: dict | None = None):
        if not self.base.startswith(("http://", "https://")):
            raise GNS3Error(f"GNS3 server URL must be http(s)://, got {self.base}")
        data = json.dumps(body).encode() if body is not None else None
        req = urllib.request.Request(self.base + path, data=data, method=method)  # noqa: S310 - scheme checked above
        req.add_header("Content-Type", "application/json")
        if self.auth:
            req.add_header("Authorization", self.auth)
        try:
            with self.opener.open(req, timeout=self.timeout) as resp:  # noqa: S310 - scheme checked above
                raw = resp.read()
        except urllib.error.HTTPError as exc:
            detail = exc.read().decode(errors="replace")
            try:
                detail = json.loads(detail).get("message", detail)
            except ValueError:
                pass
            raise GNS3Error(f"{method} {path} -> HTTP {exc.code}: {detail}") from None
        except urllib.error.URLError as exc:
            raise GNS3Error(f"cannot reach GNS3 server at {self.base}: {exc.reason}") from None
        return json.loads(raw) if raw else None

    def get(self, path):
        return self.request("GET", path)

    def post(self, path, body=None):
        return self.request("POST", path, body or {})

    def put(self, path, body):
        return self.request("PUT", path, body)

    def delete(self, path):
        return self.request("DELETE", path)


def _template_hits(templates: list[dict], cdef: dict, exact: str | None = None) -> list[dict]:
    if exact:
        return [t for t in templates if t["name"] == exact]
    rx = re.compile(cdef["template"], re.I)
    ex = re.compile(cdef["exclude"], re.I) if cdef.get("exclude") else None
    return [t for t in templates
            if rx.search(t["name"])
            and (not cdef.get("template_type") or t.get("template_type") == cdef["template_type"])
            and not (ex and ex.search(t["name"]))]


def match_templates(templates: list[dict], needed: set[str], mapping: dict,
                    overrides: dict[str, str]) -> tuple[dict[str, dict], dict[str, str], list[str]]:
    """Choose a template per class from what is installed.

    Returns (chosen, substitutions, missing): chosen[cls] is the template dict,
    substitutions[cls] the fallback class actually used (e.g. iosv -> iou-l3).
    """
    chosen: dict[str, dict] = {}
    subs: dict[str, str] = {}
    missing: list[str] = []
    for cls in sorted(needed):
        candidates = [cls] + list(mapping.get("fallbacks", {}).get(cls, []))
        for cand in candidates:
            hits = _template_hits(templates, mapping["classes"][cand], overrides.get(cand))
            if hits:
                chosen[cls] = hits[0]
                if cand != cls:
                    subs[cls] = cand
                break
        else:
            missing.append(cls)
    return chosen, subs, missing


def needed_classes(plan: LabPlan) -> set[str]:
    return {n.cls for n in plan.nodes.values() if n.cls not in ("?", "skip")}


def resolve_templates(client: GNS3Client, plan: LabPlan, mapping: dict,
                      overrides: dict[str, str]) -> tuple[dict[str, dict], dict[str, str]]:
    chosen, subs, missing = match_templates(client.get("/templates"), needed_classes(plan), mapping, overrides)
    if missing:
        lines = []
        for cls in missing:
            cdef = mapping["classes"][cls]
            alt = mapping.get("fallbacks", {}).get(cls, [])
            lines.append(f"  - {cls}: no template matching /{overrides.get(cls, cdef['template'])}/"
                         + (f" (or fallback {', '.join(alt)})" if alt else "")
                         + f"  -> import: {cdef.get('appliance', 'see docs/lab-platforms/gns3.md')}")
        raise GNS3Error("missing GNS3 templates on the server:\n" + "\n".join(lines)
                        + "\nInstall them or pass --template CLASS='Exact template name'.")
    for cls, alt in subs.items():
        LOG.info("class %s not installed: using %s template '%s' instead", cls, alt, chosen[cls]["name"])
    return chosen, subs


def build_project(client: GNS3Client, plan: LabPlan, mapping: dict, overrides: dict[str, str],
                  project_name: str | None = None, replace: bool = False, compute: str = "local") -> dict:
    version = client.get("/version")
    if not str(version.get("version", "")).startswith("2."):
        LOG.warning("GNS3 server version %s: this tool targets the v2 API (GNS3 2.2.x)", version.get("version"))
    templates, subs = resolve_templates(client, plan, mapping, overrides)
    name = project_name or plan.lab_id
    existing = [p for p in client.get("/projects") if p["name"] == name]
    if existing:
        if not replace:
            raise GNS3Error(f"project '{name}' already exists on the server (use --replace to rebuild it)")
        client.delete(f"/projects/{existing[0]['project_id']}")
    project = client.post("/projects", {"name": name})
    try:
        _populate(client, plan, mapping, templates, subs, project["project_id"], compute)
    except GNS3Error as exc:
        # do not leave a half-built project behind
        try:
            client.delete(f"/projects/{project['project_id']}")
        except GNS3Error:
            pass
        raise GNS3Error(f"{exc}\n(the partially built project '{name}' was removed)") from None
    return project


def _populate(client: GNS3Client, plan: LabPlan, mapping: dict, templates: dict[str, dict],
              subs: dict[str, str], pid: str, compute: str) -> None:
    node_ids: dict[str, str] = {}

    def gns3_port(ep: Endpoint) -> tuple[int, int]:
        """Translate a planned endpoint when the node uses a substitute image (e.g. IOU)."""
        cls = plan.nodes[ep.node].cls
        if cls in subs:
            return slot_port(mapping["classes"][subs[cls]]["naming"], ep.adapter)
        return ep.adapter, ep.port

    for npl in plan.nodes.values():
        if npl.cls in ("?", "skip"):
            continue
        tmpl = templates[npl.cls]
        node = client.post(f"/projects/{pid}/templates/{tmpl['template_id']}",
                           {"x": npl.x, "y": npl.y, "compute_id": compute})
        update: dict = {"name": npl.name}
        if npl.cls == "ethernet-switch":
            ports = dict(npl.switch_ports)
            for p in range(max(8, max(ports, default=0) + 1)):
                ports.setdefault(p, {"name": f"Ethernet{p}", "port_number": p, "type": "access",
                                     "vlan": 1, "ethertype": "0x8100"})
            update["properties"] = {"ports_mapping": [ports[k] for k in sorted(ports)]}
        elif node.get("node_type") == "iou":
            groups = (npl.adapters_needed + 3) // 4 if subs.get(npl.cls) else npl.adapters_needed
            current = int(node.get("properties", {}).get("ethernet_adapters") or 0)
            if groups > current:
                update["properties"] = {"ethernet_adapters": groups}
        elif node.get("node_type") in ("qemu", "docker", "virtualbox", "vmware"):
            current = int(node.get("properties", {}).get("adapters") or 0)
            if npl.adapters_needed > current:
                update["properties"] = {"adapters": npl.adapters_needed}
        node = client.put(f"/projects/{pid}/nodes/{node['node_id']}", update)
        node_ids[npl.name] = node["node_id"]
        used = f"{npl.cls} as {subs[npl.cls]}" if npl.cls in subs else npl.cls
        LOG.info("node %-14s %-22s from template '%s'", npl.name, used, tmpl["name"])
    for a, b in plan.links:
        (aa, ap), (ba, bp) = gns3_port(a), gns3_port(b)
        client.post(f"/projects/{pid}/links", {"nodes": [
            {"node_id": node_ids[a.node], "adapter_number": aa, "port_number": ap},
            {"node_id": node_ids[b.node], "adapter_number": ba, "port_number": bp}]})
        LOG.info("link %s:%s <-> %s:%s", a.node, a.iface, b.node, b.iface)


# --------------------------------------------------------------------------- console config push
IAC, DONT, DO, WONT, WILL, SB, SE = 255, 254, 253, 252, 251, 250, 240


class TelnetConsole:
    """Tiny telnet client for GNS3 node consoles (telnetlib was removed in Python 3.13)."""

    def __init__(self, host: str, port: int, timeout: float = 10.0):
        self.sock = socket.create_connection((host, port), timeout=timeout)
        self.buffer = ""

    def close(self) -> None:
        self.sock.close()

    def _filter(self, data: bytes) -> str:
        out = bytearray()
        i = 0
        while i < len(data):
            c = data[i]
            if c == IAC and i + 1 < len(data):
                cmd = data[i + 1]
                if cmd in (DO, DONT, WILL, WONT) and i + 2 < len(data):
                    opt = data[i + 2]
                    if cmd == WILL:
                        reply = DO if opt in (1, 3) else DONT      # accept ECHO and SUPPRESS-GO-AHEAD
                    elif cmd == DO:
                        reply = WILL if opt == 3 else WONT
                    else:
                        reply = None
                    if reply is not None:
                        self.sock.sendall(bytes([IAC, reply, opt]))
                    i += 3
                    continue
                if cmd == SB:
                    end = data.find(bytes([IAC, SE]), i)
                    i = len(data) if end < 0 else end + 2
                    continue
                i += 2
                continue
            out.append(c)
            i += 1
        return out.decode("utf-8", errors="replace")

    def send(self, text: str) -> None:
        self.sock.sendall(text.encode())

    def read_until(self, patterns: list[re.Pattern], timeout: float) -> tuple[int, str]:
        """Wait until one of the regexes matches the buffered output; return (index, output)."""
        deadline = time.monotonic() + timeout
        while True:
            for idx, pat in enumerate(patterns):
                m = pat.search(self.buffer)
                if m:
                    out, self.buffer = self.buffer[:m.end()], self.buffer[m.end():]
                    return idx, out
            remaining = deadline - time.monotonic()
            if remaining <= 0:
                out, self.buffer = self.buffer, ""
                return -1, out
            self.sock.settimeout(min(remaining, 1.0))
            try:
                chunk = self.sock.recv(4096)
            except TimeoutError:
                continue
            if not chunk:
                raise ConnectionError("console closed the connection")
            self.buffer += self._filter(chunk)


PROMPT_EXEC = re.compile(r"(?m)^[\w.\-]+>\s*$")
PROMPT_PRIV = re.compile(r"(?m)^[\w.\-]+#\s*$")
PROMPT_CONF = re.compile(r"(?m)^[\w.\-]+\(config[^)]*\)#\s*$")
PROMPT_ANY = re.compile(r"(?m)^[\w.\-]+(\(config[^)]*\))?[>#]\s*$")
SETUP_DIALOG = re.compile(r"initial configuration dialog\?\s*\[yes/no\]:", re.I)
AUTOINSTALL = re.compile(r"terminate autoinstall\?\s*\[yes\]:", re.I)
PRESS_RETURN = re.compile(r"Press RETURN to get started", re.I)
PASSWORD = re.compile(r"(?m)^\s*(Username|Password):\s*$")
IOS_ERROR = re.compile(r"^% (Invalid|Incomplete|Ambiguous|Unknown|Bad)", re.M)
BANNER = re.compile(r"^banner\s+\S+\s+(\^C|\S)")


def prepare_config_lines(text: str, secret: str) -> list[str]:
    """Turn a show-run style file into lines safe to paste into config mode.

    - comments, blank lines and the final `end` are dropped
    - CHANGE_ME_LAB_ONLY is replaced with the lab secret (in memory only)
    - banners printed with the ^C delimiter get a single-character delimiter that
      does not occur in the banner text (pasting a literal "^C" breaks IOS)
    """
    raw_lines = text.splitlines()
    lines: list[str] = []
    i = 0
    while i < len(raw_lines):
        line = raw_lines[i].rstrip().replace(PLACEHOLDER, secret)
        i += 1
        if not line or line.startswith("!") or line == "end":
            continue
        if line.startswith(("Building configuration", "Current configuration")):
            continue
        m = BANNER.match(line)
        if not m:
            lines.append(line)
            continue
        delim = m.group(1)
        block = [line]
        if delim not in line[m.end():]:
            while i < len(raw_lines):
                nxt = raw_lines[i].rstrip()
                i += 1
                block.append(nxt)
                if delim in nxt:
                    break
        if delim == "^C":
            body = "\n".join(block).replace("^C", "")
            safe = next((c for c in "#$%&@|~" if c not in body), None)
            if safe is None:
                raise PlanError("cannot choose a delimiter for the banner")
            block = [b.replace("^C", safe) for b in block]
        lines.extend(block)
    return lines


class IOSConsoleSession:
    def __init__(self, console: TelnetConsole, line_timeout: float = 8.0):
        self.c = console
        self.line_timeout = line_timeout

    def reach_privileged(self, boot_timeout: float) -> None:
        deadline = time.monotonic() + boot_timeout
        pats = [SETUP_DIALOG, AUTOINSTALL, PRESS_RETURN, PASSWORD, PROMPT_PRIV, PROMPT_EXEC, PROMPT_CONF]
        while time.monotonic() < deadline:
            self.c.send("\r")
            idx, _ = self.c.read_until(pats, timeout=10)
            if idx == 0:
                self.c.send("no\r")
            elif idx == 1:
                self.c.send("yes\r")
            elif idx == 3:
                raise GNS3Error("console asks for credentials: clear the device or log in manually first")
            elif idx == 4:
                return
            elif idx == 5:
                self.c.send("enable\r")
                j, _ = self.c.read_until([PROMPT_PRIV, PASSWORD], timeout=10)
                if j == 0:
                    return
                raise GNS3Error("enable asks for a password: the device already has a config")
            elif idx == 6:
                self.c.send("end\r")
        raise GNS3Error(f"device did not reach the privileged prompt within {boot_timeout:.0f}s (still booting?)")

    def run(self, command: str, timeout: float | None = None) -> str:
        self.c.send(command + "\r")
        _, out = self.c.read_until([PROMPT_ANY], timeout=timeout or self.line_timeout)
        return out

    def apply(self, lines: list[str], generate_ssh_keys: bool = False) -> list[str]:
        """Paste config lines; return a list of lines IOS rejected."""
        self.run("terminal length 0")
        self.c.send("configure terminal\r")
        self.c.read_until([PROMPT_CONF], timeout=self.line_timeout)
        rejected = self._paste(lines)
        if generate_ssh_keys:
            self.run("crypto key generate rsa modulus 2048", timeout=180)
        if rejected:
            # second pass: lines that depended on later lines or on the RSA keys (e.g. ip ssh ...)
            rejected = self._paste(rejected)
        self.run("end")
        self.run("write memory", timeout=120)
        return rejected

    def _paste(self, lines: list[str]) -> list[str]:
        rejected = []
        banner_delim: str | None = None
        for line in lines:
            if banner_delim is not None:
                # inside a multi-line banner IOS shows no prompt until the closing delimiter
                self.c.send(line + "\r")
                time.sleep(0.05)
                if banner_delim in line:
                    banner_delim = None
                    self.c.read_until([PROMPT_CONF], timeout=self.line_timeout)
                continue
            m = BANNER.match(line)
            if m and m.group(1) not in line[m.end():]:
                banner_delim = m.group(1)
                self.c.send(line + "\r")
                time.sleep(0.05)
                continue
            out = self.run(line)
            if IOS_ERROR.search(out):
                rejected.append(line)
        return rejected


def push_config(host: str, port: int, cfg: Path, secret: str, boot_timeout: float,
                convert: tuple[str, str] | None = None) -> list[str]:
    text = cfg.read_text(encoding="utf-8")
    if convert:
        text = convert_interfaces(text, *convert)
    lines = prepare_config_lines(text, secret)
    ssh = "transport input ssh" in text
    console = TelnetConsole(host, port)
    try:
        session = IOSConsoleSession(console)
        session.reach_privileged(boot_timeout)
        return session.apply(lines, generate_ssh_keys=ssh)
    finally:
        console.close()


def push_project_configs(client: GNS3Client, plan: LabPlan, project_name: str, secret: str,
                         boot_timeout: float, mapping: dict | None = None,
                         overrides: dict[str, str] | None = None) -> int:
    mapping = mapping or load_mapping()
    # same template choice as the build, so substituted images get renamed interfaces
    _, subs, _ = match_templates(client.get("/templates"), needed_classes(plan), mapping, overrides or {})
    projects = [p for p in client.get("/projects") if p["name"] == project_name]
    if not projects:
        raise GNS3Error(f"project '{project_name}' not found on the server (run build first)")
    pid = projects[0]["project_id"]
    client.post(f"/projects/{pid}/open")
    nodes = {n["name"]: n for n in client.get(f"/projects/{pid}/nodes")}
    failures = 0
    for npl in plan.nodes.values():
        if not npl.config or npl.name not in nodes:
            continue
        node = nodes[npl.name]
        host = node.get("console_host") or client.host
        if host in ("0.0.0.0", "::", "127.0.0.1", "localhost"):  # noqa: S104 - comparing, not binding
            host = client.host
        convert = None
        if npl.cls in subs:
            convert = (mapping["classes"][npl.cls]["naming"], mapping["classes"][subs[npl.cls]]["naming"])
        LOG.info("pushing %s to %s (console %s:%s)%s", npl.config.relative_to(REPO_ROOT), npl.name, host,
                 node["console"], f" [interfaces {convert[0]} -> {convert[1]}]" if convert else "")
        try:
            rejected = push_config(host, int(node["console"]), npl.config, secret, boot_timeout, convert)
        except (GNS3Error, OSError) as exc:
            failures += 1
            LOG.error("%s: %s", npl.name, exc)
            continue
        for line in rejected:
            LOG.warning("%s rejected: %s", npl.name, line)
        LOG.info("%s: config applied (%d line(s) rejected)", npl.name, len(rejected))
    return failures


# --------------------------------------------------------------------------- CLI
def _lab_dirs(args) -> list[Path]:
    if getattr(args, "all", False):
        return all_lab_dirs()
    if not args.lab:
        raise SystemExit("give a lab directory or --all")
    lab = Path(args.lab)
    if not (lab / "lab.yaml").is_file():
        raise SystemExit(f"{lab}/lab.yaml not found")
    return [lab]


def _overrides(values: list[str]) -> dict[str, str]:
    out = {}
    for v in values or []:
        cls, _, name = v.partition("=")
        out[cls.strip()] = name.strip()
    return out


def _secret() -> str:
    secret = os.environ.get("LAB_SECRET")
    if not secret:
        secret = getpass.getpass("Lab secret to use instead of CHANGE_ME_LAB_ONLY: ")
    if not secret or re.search(r"\s", secret):
        raise SystemExit("the lab secret must be a non-empty string without spaces")
    return secret


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--mapping", type=Path, default=DEFAULT_MAPPING, help="template mapping file")
    parser.add_argument("-v", "--verbose", action="store_true")
    sub = parser.add_subparsers(dest="cmd", required=True)

    p_plan = sub.add_parser("plan", help="offline mapping check")
    p_plan.add_argument("lab", nargs="?")
    p_plan.add_argument("--all", action="store_true", help="check every lab.yaml in the repository")
    p_plan.add_argument("--configs", choices=["initial", "final", "none"], default="final")

    for name in ("build", "push"):
        p = sub.add_parser(name)
        p.add_argument("lab")
        p.add_argument("--server", default=os.environ.get("GNS3_SERVER", "http://127.0.0.1:3080"))
        p.add_argument("--user", default=os.environ.get("GNS3_USER"))
        p.add_argument("--project", help="project name (default: the lab id)")
        p.add_argument("--configs", choices=["initial", "final", "none"], default="initial",
                       help="which configs to push (default: initial = the lab's starting point)")
        p.add_argument("--boot-timeout", type=float, default=600, help="seconds to wait for each device")
        p.add_argument("--use-proxy", action="store_true", help="honour HTTP(S)_PROXY for the GNS3 API")
        p.add_argument("--template", action="append", metavar="CLASS=NAME", help="exact template for a class")
        if name == "build":
            p.add_argument("--replace", action="store_true", help="delete an existing project with the same name")
            p.add_argument("--start", action="store_true", help="start all nodes after building")
            p.add_argument("--push-configs", action="store_true", help="push configs after starting (implies --start)")
            p.add_argument("--compute", default="local")

    args = parser.parse_args(argv)
    logging.basicConfig(level=logging.DEBUG if args.verbose else logging.INFO, format="%(levelname)s %(message)s")
    mapping = load_mapping(args.mapping)

    if args.cmd == "plan":
        dirs = _lab_dirs(args)
        plans = [build_plan(d, mapping, args.configs) for d in dirs]
        for pl in plans:
            print_plan(pl, mapping, verbose=not args.all or args.verbose)
        bad = [p for p in plans if not p.ok]
        nodes = sum(len([n for n in p.nodes.values() if not n.skip_reason]) for p in plans)
        links = sum(len(p.links) for p in plans)
        skipped = sum(len(p.skipped_links) for p in plans)
        print(f"[gns3] {'FAILED' if bad else 'OK'}: {len(plans)} lab(s), {nodes} GNS3 nodes, {links} links, "
              f"{skipped} non-cable link(s) skipped, {len(bad)} lab(s) with errors")
        return 1 if bad else 0

    plan = build_plan(Path(args.lab), mapping, args.configs)
    print_plan(plan, mapping)
    if not plan.ok:
        return 1
    password = os.environ.get("GNS3_PASSWORD") if args.user else None
    if args.user and password is None:
        password = getpass.getpass(f"GNS3 password for {args.user}: ")
    client = GNS3Client(args.server, args.user, password, use_proxy=args.use_proxy)
    project_name = args.project or plan.lab_id
    try:
        if args.cmd == "build":
            project = build_project(client, plan, mapping, _overrides(args.template), project_name,
                                    replace=args.replace, compute=args.compute)
            LOG.info("project '%s' created (%s)", project["name"], project["project_id"])
            if args.start or args.push_configs:
                client.post(f"/projects/{project['project_id']}/nodes/start")
                LOG.info("nodes started")
            if not args.push_configs:
                return 0
        secret = _secret() if any(n.config for n in plan.nodes.values()) else ""
        overrides = _overrides(getattr(args, "template", None))
        failures = push_project_configs(client, plan, project_name, secret, args.boot_timeout, mapping, overrides)
        return 1 if failures else 0
    except GNS3Error as exc:
        LOG.error("%s", exc)
        return 1


if __name__ == "__main__":
    sys.exit(main())
