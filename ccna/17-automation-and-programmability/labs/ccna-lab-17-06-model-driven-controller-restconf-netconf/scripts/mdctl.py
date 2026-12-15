#!/usr/bin/env python3
"""Lab 17-06 - mdctl, a model-driven teaching controller.

Northbound: REST/JSON over HTTP with a bearer token (CONTROLLER_TOKEN).
Southbound: per device, RESTCONF (HTTPS, JSON) or NETCONF (SSH port 830, XML), both using
the standard ietf-interfaces / ietf-ip YANG models. --sim replaces both with in-memory
devices that print the payload they would have received (offline practice and tests).

  python3 scripts/mdctl.py --bind 10.0.99.100 --port 8080            # real devices
  python3 scripts/mdctl.py --sim                                     # offline

Northbound endpoints (prefix /api/v1, token required except /health):
  GET /health · GET /devices · GET /services · PUT|DELETE /services/<NAME>
  POST /deployments {"dry_run": bool} · GET /compliance
"""
from __future__ import annotations

import argparse
import hmac
import json
import os
import re
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

import yaml

from md_core import (
    GET_FILTER,
    desired_model,
    diff,
    netconf_config,
    normalise_netconf,
    normalise_restconf,
    restconf_body,
    validate_service,
)

LAB = Path(__file__).resolve().parent.parent
IF_PATH = "ietf-interfaces:interfaces"


def _creds() -> tuple[str, str]:
    user, password = os.environ.get("SB_USER", "netadmin"), os.environ.get("SB_PASSWORD", "")
    if not password:
        raise SystemExit("set SB_PASSWORD in the environment")
    return user, password


class RestconfDriver:
    kind = "restconf"

    def __init__(self, host: str):
        import requests

        self.base = f"https://{host}/restconf/data"
        self.session = requests.Session()
        self.session.auth = _creds()
        verify = os.environ.get("SB_VERIFY", "true")
        self.session.verify = False if verify.lower() == "false" else (True if verify.lower() == "true" else verify)
        self.session.headers.update({"Accept": "application/yang-data+json",
                                     "Content-Type": "application/yang-data+json"})

    def read_managed(self) -> dict:
        r = self.session.get(f"{self.base}/{IF_PATH}", timeout=15)
        r.raise_for_status()
        return normalise_restconf(r.json())

    def apply(self, ops: list[dict]) -> list[str]:
        log = []
        for op in ops:
            url = f"{self.base}/{IF_PATH}/interface={op['interface']}"
            if op["op"] == "delete":
                r = self.session.delete(url, timeout=15)
            else:
                body = restconf_body(op["interface"], op)
                r = self.session.put(url, data=json.dumps(body), timeout=15)
            r.raise_for_status()
            log.append(f"{'DELETE' if op['op'] == 'delete' else 'PUT'} {op['interface']} -> HTTP {r.status_code}")
        return log


class NetconfDriver:
    kind = "netconf"

    def __init__(self, host: str):
        self.host = host

    def _connect(self):
        from ncclient import manager

        user, password = _creds()
        verify = os.environ.get("SB_HOSTKEY_VERIFY", "true").lower() != "false"
        return manager.connect(host=self.host, port=830, username=user, password=password,
                               hostkey_verify=verify, device_params={"name": "iosxe"}, timeout=30)

    def read_managed(self) -> dict:
        with self._connect() as m:
            return normalise_netconf(m.get_config(source="running", filter=("subtree", GET_FILTER)).data_xml)

    def apply(self, ops: list[dict]) -> list[str]:
        with self._connect() as m:
            reply = m.edit_config(target="running", config=netconf_config(ops))
        return [f"edit-config ({len(ops)} operation(s)) -> {'<ok/>' if reply.ok else reply.errors}"]


class SimDriver:
    """In-memory device. Prints the exact payload the real southbound API would carry."""

    def __init__(self, kind: str, quiet: bool = False):
        self.kind, self.quiet = kind, quiet
        self.interfaces: dict[str, dict] = {}

    def read_managed(self) -> dict:
        return {k: dict(v) for k, v in self.interfaces.items()}

    def apply(self, ops: list[dict]) -> list[str]:
        if not self.quiet:
            if self.kind == "netconf":
                print(f"[sim netconf] <edit-config><target><running/></target>{netconf_config(ops)}</edit-config>")
            else:
                for op in ops:
                    body = "" if op["op"] == "delete" else json.dumps(restconf_body(op["interface"], op))
                    print(f"[sim restconf] {'DELETE' if op['op'] == 'delete' else 'PUT'} "
                          f"/restconf/data/{IF_PATH}/interface={op['interface']} {body}")
        for op in ops:
            if op["op"] == "delete":
                self.interfaces.pop(op["interface"], None)
            else:
                self.interfaces[op["interface"]] = {"description": op["description"], "ipv4": op["ipv4"]}
        return [f"{op['op']} {op['interface']}" for op in ops]


class Controller:
    def __init__(self, inventory: dict, drivers: dict, token: str):
        self.inventory, self.drivers, self.token = inventory, drivers, token
        self.services: dict[str, dict] = {}
        self.lock = threading.Lock()

    def _per_device(self, dry_run: bool) -> dict:
        report = {}
        for device, driver in sorted(self.drivers.items()):
            start = time.perf_counter()
            entry = {"southbound": driver.kind, "operations": [], "status": "compliant"}
            try:
                ops = diff(desired_model(device, self.services), driver.read_managed())
                entry["operations"] = ops
                if ops:
                    entry["status"] = "drift" if dry_run else "applied"
                    if not dry_run:
                        entry["log"] = driver.apply(ops)
            except Exception as exc:  # report per device; the others still run
                entry["status"], entry["error"] = "failed", str(exc)
            entry["seconds"] = round(time.perf_counter() - start, 2)
            report[device] = entry
        return report

    def deploy(self, dry_run: bool) -> dict:
        with self.lock:
            return {"dry_run": dry_run, "devices": self._per_device(dry_run)}

    def compliance(self) -> dict:
        with self.lock:
            devices = self._per_device(dry_run=True)
        return {"compliant": all(d["status"] == "compliant" for d in devices.values()), "devices": devices}


def make_handler(ctrl: Controller):
    class Handler(BaseHTTPRequestHandler):
        server_version = "mdctl/1.0"

        def log_message(self, fmt, *args):  # one line per request on stderr, like an access log
            sys.stderr.write(f"[northbound] {self.command} {self.path} {args[1] if len(args) > 1 else ''}\n")

        def _send(self, status, body=None):
            data = b"" if body is None else json.dumps(body, indent=2).encode()
            self.send_response(status)
            if body is not None:
                self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)

        def _body(self):
            if self.headers.get("Content-Type", "").split(";")[0] != "application/json":
                self._send(415, {"error": "Content-Type must be application/json"})
                return None
            try:
                return json.loads(self.rfile.read(int(self.headers.get("Content-Length") or 0)) or b"{}")
            except json.JSONDecodeError as exc:
                self._send(400, {"error": f"invalid JSON: {exc}"})
                return None

        def _route(self, method):
            path = self.path.split("?")[0].rstrip("/").removeprefix("/api/v1")
            if method == "GET" and path == "/health":
                return self._send(200, {"status": "ok"})
            auth = self.headers.get("Authorization", "")
            if not (auth.startswith("Bearer ") and hmac.compare_digest(auth[7:], ctrl.token)):
                return self._send(401, {"error": "missing or invalid bearer token"})
            if method == "GET" and path == "/devices":
                return self._send(200, {n: {"host": d["host"], "southbound": d["southbound"], "pool": d["pool"]}
                                        for n, d in ctrl.inventory["devices"].items()})
            if method == "GET" and path == "/services":
                return self._send(200, ctrl.services)
            m = re.fullmatch(r"/services/([^/]+)", path)
            if m and method == "PUT":
                body = self._body()
                if body is None:
                    return None
                with ctrl.lock:
                    errors = validate_service(m.group(1), body, ctrl.services, ctrl.inventory)
                    if errors:
                        return self._send(422, {"errors": errors})
                    existed = m.group(1) in ctrl.services
                    ctrl.services[m.group(1)] = {k: body[k] for k in ("device", "loopback", "address")}
                return self._send(200 if existed else 201, ctrl.services[m.group(1)])
            if m and method == "DELETE":
                with ctrl.lock:
                    found = ctrl.services.pop(m.group(1), None)
                return self._send(204) if found else self._send(404, {"error": "no such service"})
            if method == "POST" and path == "/deployments":
                body = self._body()
                if body is None:
                    return None
                return self._send(201, ctrl.deploy(bool(body.get("dry_run", False))))
            if method == "GET" and path == "/compliance":
                return self._send(200, ctrl.compliance())
            return self._send(404, {"error": f"{method} {path} not found"})

        def do_GET(self):  # noqa: N802
            self._route("GET")

        def do_PUT(self):  # noqa: N802
            self._route("PUT")

        def do_POST(self):  # noqa: N802
            self._route("POST")

        def do_DELETE(self):  # noqa: N802
            self._route("DELETE")

    return Handler


def build_drivers(inventory: dict, sim: bool, quiet: bool = False) -> dict:
    drivers = {}
    for name, dev in inventory["devices"].items():
        if sim:
            drivers[name] = SimDriver(dev["southbound"], quiet)
        elif dev["southbound"] == "restconf":
            drivers[name] = RestconfDriver(dev["host"])
        else:
            drivers[name] = NetconfDriver(dev["host"])
    return drivers


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--bind", default="127.0.0.1")
    ap.add_argument("--port", type=int, default=8080)
    ap.add_argument("--inventory", default=str(LAB / "scripts" / "inventory.yaml"))
    ap.add_argument("--sim", action="store_true", help="in-memory devices instead of RESTCONF/NETCONF")
    args = ap.parse_args()
    token = os.environ.get("CONTROLLER_TOKEN", "")
    if len(token) < 16:
        print("set CONTROLLER_TOKEN (16+ characters)")
        return 3
    with open(args.inventory, encoding="utf-8") as fh:
        inventory = yaml.safe_load(fh)
    ctrl = Controller(inventory, build_drivers(inventory, args.sim), token)
    server = ThreadingHTTPServer((args.bind, args.port), make_handler(ctrl))
    print(f"mdctl on http://{args.bind}:{args.port}/api/v1 - southbound: "
          + ", ".join(f"{n}={d.kind}" for n, d in sorted(ctrl.drivers.items())))
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    return 0


if __name__ == "__main__":
    sys.exit(main())
