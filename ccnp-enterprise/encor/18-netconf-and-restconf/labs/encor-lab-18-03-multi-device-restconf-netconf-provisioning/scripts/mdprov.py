#!/usr/bin/env python3
"""Model-driven provisioning of loopbacks and static routes on several IOS XE routers.

Each device in the intent file is managed over RESTCONF or NETCONF with the same YANG models
(ietf-interfaces for loopbacks, Cisco-IOS-XE-native for static routes):

  plan     print every RESTCONF request / NETCONF edit-config the tool would send (no device needed)
  apply    send them; loopbacks are replaced (PUT / operation="replace") so re-running is idempotent,
           routes are merged (PATCH / merge); --prune also deletes static routes not in the intent
  verify   read the configuration back and report missing or extra loopbacks/routes (exit 1 on drift)

Credentials: LAB_NET_USER / LAB_NET_PASSWORD or a prompt. TLS: --ca-bundle (per-device PEM files
named <device>.pem in that directory) or --insecure (lab only, warns). NETCONF verifies SSH host keys.

Examples
  python3 mdprov.py intent.yaml plan
  python3 mdprov.py intent.yaml --ca-dir certs apply --prune
  python3 mdprov.py intent.yaml --ca-dir certs verify
"""
from __future__ import annotations

import argparse
import getpass
import ipaddress
import json
import os
import sys
from pathlib import Path
from urllib.parse import quote
from xml.sax.saxutils import escape

import yaml

IF_NS = "urn:ietf:params:xml:ns:yang:ietf-interfaces"
IP_NS = "urn:ietf:params:xml:ns:yang:ietf-ip"
NATIVE_NS = "http://cisco.com/ns/yang/Cisco-IOS-XE-native"
NC_NS = "urn:ietf:params:xml:ns:netconf:base:1.0"
ROUTE_LIST = "ip-route-interface-forwarding-list"


# ---------------------------------------------------------------- intent
def load_intent(path: Path) -> dict:
    intent = yaml.safe_load(path.read_text(encoding="utf-8")) or {}
    for name, dev in (intent.get("devices") or {}).items():
        if dev.get("api") not in ("restconf", "netconf"):
            raise ValueError(f"{name}: api must be restconf or netconf")
        ipaddress.ip_address(dev["host"])
        for lo in dev.get("loopbacks", []):
            if not lo["name"].startswith("Loopback"):
                raise ValueError(f"{name}: {lo['name']} is not a loopback")
            ipaddress.IPv4Interface(f"{lo['ip']}/{lo['mask']}")
        for rt in dev.get("static_routes", []):
            net = ipaddress.IPv4Network(f"{rt['prefix']}/{rt['mask']}")
            if str(net.network_address) != rt["prefix"]:
                raise ValueError(f"{name}: {rt['prefix']}/{rt['mask']} has host bits set")
            ipaddress.ip_address(rt["next_hop"])
    return intent


def route_key(rt: dict) -> tuple[str, str]:
    return rt["prefix"], rt["mask"]


# ---------------------------------------------------------------- RESTCONF payloads
def rc_loopback(lo: dict) -> tuple[str, str, dict]:
    body = {"ietf-interfaces:interface": {
        "name": lo["name"], "description": lo.get("description", ""), "type": "iana-if-type:softwareLoopback",
        "enabled": True, "ietf-ip:ipv4": {"address": [{"ip": lo["ip"], "netmask": lo["mask"]}]}}}
    return "PUT", f"ietf-interfaces:interfaces/interface={quote(lo['name'], safe='')}", body


def rc_routes(routes: list[dict]) -> tuple[str, str, dict]:
    entries = [{"prefix": r["prefix"], "mask": r["mask"], "fwd-list": [{"fwd": r["next_hop"]}]} for r in routes]
    return "PATCH", "Cisco-IOS-XE-native:native/ip/route", {"Cisco-IOS-XE-native:route": {ROUTE_LIST: entries}}


def rc_route_delete(prefix: str, mask: str) -> tuple[str, str, None]:
    return "DELETE", f"Cisco-IOS-XE-native:native/ip/route/{ROUTE_LIST}={quote(prefix)},{quote(mask)}", None


# ---------------------------------------------------------------- NETCONF payloads
def nc_config(dev: dict, delete: list[tuple[str, str]] | None = None) -> str:
    los = "".join(
        f'<interface nc:operation="replace"><name>{escape(lo["name"])}</name>'
        f'<description>{escape(lo.get("description", ""))}</description>'
        f'<type xmlns:ianaift="urn:ietf:params:xml:ns:yang:iana-if-type">ianaift:softwareLoopback</type>'
        f'<enabled>true</enabled><ipv4 xmlns="{IP_NS}"><address><ip>{lo["ip"]}</ip>'
        f'<netmask>{lo["mask"]}</netmask></address></ipv4></interface>'
        for lo in dev.get("loopbacks", []))
    routes = "".join(
        f"<{ROUTE_LIST}><prefix>{r['prefix']}</prefix><mask>{r['mask']}</mask>"
        f"<fwd-list><fwd>{r['next_hop']}</fwd></fwd-list></{ROUTE_LIST}>"
        for r in dev.get("static_routes", []))
    routes += "".join(f'<{ROUTE_LIST} nc:operation="delete"><prefix>{p}</prefix><mask>{m}</mask></{ROUTE_LIST}>'
                      for p, m in delete or [])
    return (f'<config xmlns="{NC_NS}" xmlns:nc="{NC_NS}"><interfaces xmlns="{IF_NS}">{los}</interfaces>'
            f'<native xmlns="{NATIVE_NS}"><ip><route>{routes}</route></ip></native></config>')


# A complete <filter> element: ncclient's ("subtree", ...) form accepts only one top-level node.
NC_FILTER = (f'<filter xmlns="{NC_NS}" type="subtree"><interfaces xmlns="{IF_NS}"/>'
             f'<native xmlns="{NATIVE_NS}"><ip><route/></ip></native></filter>')


# ---------------------------------------------------------------- drift
def drift(dev: dict, actual_loopbacks: dict[str, str], actual_routes: dict[tuple[str, str], str]) -> list[str]:
    out = []
    for lo in dev.get("loopbacks", []):
        if actual_loopbacks.get(lo["name"]) != lo["ip"]:
            out.append(f"loopback {lo['name']} {lo['ip']} missing or different ({actual_loopbacks.get(lo['name'])})")
    wanted = {route_key(r): r["next_hop"] for r in dev.get("static_routes", [])}
    for key, hop in wanted.items():
        if actual_routes.get(key) != hop:
            out.append(f"route {key[0]}/{key[1]} via {hop} missing or different ({actual_routes.get(key)})")
    out += [f"extra route {k[0]}/{k[1]} via {v} (not in intent)" for k, v in actual_routes.items() if k not in wanted]
    return out


# ---------------------------------------------------------------- transports
def credentials() -> tuple[str, str]:
    user = os.environ.get("LAB_NET_USER") or input("Username: ").strip()
    return user, os.environ.get("LAB_NET_PASSWORD") or getpass.getpass("Password: ")


class Restconf:
    def __init__(self, name: str, dev: dict, auth: tuple[str, str], verify: bool | str):
        import requests  # late import: plan works without it

        self.s = requests.Session()
        self.s.auth, self.s.verify = auth, verify
        self.s.headers.update({"Accept": "application/yang-data+json", "Content-Type": "application/yang-data+json"})
        self.base, self.name = f"https://{dev['host']}/restconf/data/", name

    def send(self, method: str, path: str, body: dict | None = None):
        resp = self.s.request(method, self.base + path, data=json.dumps(body) if body else None, timeout=(5, 30))
        print(f"  {self.name}: {method} {path} -> {resp.status_code}")
        if resp.status_code >= 400 and not (method == "GET" and resp.status_code == 404):
            try:
                err = resp.json()["ietf-restconf:errors"]["error"][0]
                detail = f"{err.get('error-tag')}: {err.get('error-message', '')} at {err.get('error-path', '-')}"
            except (ValueError, KeyError, IndexError):
                detail = resp.text[:200]
            raise RuntimeError(f"{self.name} {method} {path}: HTTP {resp.status_code} {detail}")
        return resp

    def state(self) -> tuple[dict[str, str], dict[tuple[str, str], str]]:
        ifs = self.send("GET", "ietf-interfaces:interfaces").json().get("ietf-interfaces:interfaces", {})
        los = {i["name"]: i.get("ietf-ip:ipv4", {}).get("address", [{}])[0].get("ip")
               for i in ifs.get("interface", []) if i["name"].startswith("Loopback")}
        resp = self.send("GET", "Cisco-IOS-XE-native:native/ip/route")
        entries = resp.json().get("Cisco-IOS-XE-native:route", {}).get(ROUTE_LIST, []) if resp.status_code == 200 else []
        routes = {(e["prefix"], e["mask"]): (e.get("fwd-list") or [{}])[0].get("fwd") for e in entries}
        return los, routes


class Netconf:
    def __init__(self, name: str, dev: dict, auth: tuple[str, str], hostkey_verify: bool):
        from ncclient import manager

        self.name = name
        self.m = manager.connect(host=dev["host"], port=830, username=auth[0], password=auth[1],
                                 hostkey_verify=hostkey_verify, look_for_keys=False, allow_agent=False,
                                 device_params={"name": "iosxe"}, timeout=30)

    def edit(self, config: str) -> None:
        from ncclient.operations import RPCError

        try:
            self.m.edit_config(target="running", config=config, error_option="rollback-on-error")
            print(f"  {self.name}: edit-config running -> ok")
        except RPCError as exc:
            raise RuntimeError(f"{self.name} rpc-error {exc.tag}: {exc.message} at {exc.path}") from exc

    def state(self) -> tuple[dict[str, str], dict[tuple[str, str], str]]:
        data = self.m.get_config(source="running", filter=NC_FILTER).data_ele
        ns = {"if": IF_NS, "ip": IP_NS, "n": NATIVE_NS}
        los = {i.findtext("if:name", namespaces=ns): i.findtext("ip:ipv4/ip:address/ip:ip", namespaces=ns)
               for i in data.iterfind(".//if:interface", ns)
               if (i.findtext("if:name", namespaces=ns) or "").startswith("Loopback")}
        routes = {(e.findtext("n:prefix", namespaces=ns), e.findtext("n:mask", namespaces=ns)):
                  e.findtext("n:fwd-list/n:fwd", namespaces=ns)
                  for e in data.iterfind(f".//n:{ROUTE_LIST}", ns)}
        return los, routes

    def close(self) -> None:
        self.m.close_session()


# ---------------------------------------------------------------- commands
def plan(intent: dict) -> None:
    for name, dev in intent["devices"].items():
        print(f"== {name} ({dev['api']} {dev['host']})")
        if dev["api"] == "restconf":
            reqs = [rc_loopback(lo) for lo in dev.get("loopbacks", [])]
            if dev.get("static_routes"):
                reqs.append(rc_routes(dev["static_routes"]))
            for method, path, body in reqs:
                print(f"{method} /restconf/data/{path}\n{json.dumps(body, indent=2)}")
        else:
            print("edit-config target=running error-option=rollback-on-error\n" + nc_config(dev))


def connect(name: str, dev: dict, args: argparse.Namespace, auth: tuple[str, str]):
    if dev["api"] == "restconf":
        verify: bool | str = True
        if args.insecure:
            verify = False
        elif args.ca_dir:
            verify = str(args.ca_dir / f"{name}.pem")
        return Restconf(name, dev, auth, verify)
    return Netconf(name, dev, auth, hostkey_verify=not args.no_hostkey_verify)


def run(intent: dict, args: argparse.Namespace) -> int:
    if args.insecure or args.no_hostkey_verify:
        print("WARNING: TLS or SSH host-key verification is DISABLED (lab only).", file=sys.stderr)
    auth, findings = credentials(), 0
    for name, dev in intent["devices"].items():
        print(f"== {name} ({dev['api']} {dev['host']})")
        conn = connect(name, dev, args, auth)
        try:
            if args.cmd == "apply":
                extra = []
                if args.prune:
                    _, routes = conn.state()
                    extra = [k for k in routes if k not in {route_key(r) for r in dev.get("static_routes", [])}]
                if dev["api"] == "restconf":
                    for lo in dev.get("loopbacks", []):
                        conn.send(*rc_loopback(lo))
                    if dev.get("static_routes"):
                        conn.send(*rc_routes(dev["static_routes"]))
                    for key in extra:
                        conn.send(*rc_route_delete(*key))
                else:
                    conn.edit(nc_config(dev, delete=extra))
            problems = drift(dev, *conn.state())
            findings += len(problems)
            print("  " + ("\n  ".join(problems) if problems else "in sync with intent"))
        except RuntimeError as exc:
            print(f"  ERROR {exc}", file=sys.stderr)
            findings += 1
        finally:
            if isinstance(conn, Netconf):
                conn.close()
    return 1 if findings else 0


def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("intent", type=Path)
    p.add_argument("--ca-dir", type=Path, help="directory with <device>.pem certificates for RESTCONF")
    p.add_argument("--insecure", action="store_true", help="disable RESTCONF TLS verification (lab only)")
    p.add_argument("--no-hostkey-verify", action="store_true", help="disable NETCONF SSH host-key check (lab only)")
    sub = p.add_subparsers(dest="cmd", required=True)
    sub.add_parser("plan")
    a = sub.add_parser("apply")
    a.add_argument("--prune", action="store_true", help="delete static routes that are not in the intent")
    sub.add_parser("verify")
    args = p.parse_args(argv)
    try:
        intent = load_intent(args.intent)
    except (ValueError, KeyError) as exc:
        print(f"intent error: {exc}", file=sys.stderr)
        return 2
    if args.cmd == "plan":
        plan(intent)
        return 0
    return run(intent, args)


if __name__ == "__main__":
    sys.exit(main())
