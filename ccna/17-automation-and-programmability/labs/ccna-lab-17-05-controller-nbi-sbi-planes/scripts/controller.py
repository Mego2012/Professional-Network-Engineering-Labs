#!/usr/bin/env python3
"""Lab 17-05 - a deliberately small SDN-style controller.

Northbound: REST/JSON over HTTP (bearer token), used by people and scripts.
Southbound: SSH/CLI to IOS routers with Netmiko (--southbound ssh), or an in-memory
simulation seeded from configs/initial (--southbound sim) for offline practice.

  export CONTROLLER_TOKEN="$(python3 -c 'import secrets; print(secrets.token_urlsafe(24))')"
  python3 scripts/controller.py --bind 10.0.99.100 --port 8080 --southbound ssh

Endpoints (all under /api/v1, bearer token required except /health):
  GET    /health                      liveness, no authentication
  GET    /devices                     inventory
  GET    /devices/<name>/interfaces   live read through the southbound API
  GET    /intent                      the whole intent
  PUT    /intent/ntp                  {"servers": ["10.0.99.123"]}
  PUT    /intent/segments/<NAME>      {"device": "R2", "prefix": "10.0.30.0/24", "loopback": 30}
  DELETE /intent/segments/<NAME>
  POST   /deployments                 {"dry_run": true|false} -> plan (and push) for every device
  GET    /deployments/<id>

This is a teaching tool: plain HTTP is used on an isolated lab segment. A real controller
uses HTTPS - see Task 9 in the README.
"""
from __future__ import annotations

import argparse
import copy
import hmac
import json
import os
import re
import sys
import threading
from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

import yaml

from ctrl_core import empty_intent, parse_ip_int_brief, parse_running, plan, validate_ntp, validate_segment

LAB = Path(__file__).resolve().parent.parent


class SimulatedSouthbound:
    """Keeps a running-config per device in memory and 'applies' pushed commands to it."""

    name = "sim"

    def __init__(self, devices: list[str], config_dir: Path = LAB / "configs" / "initial"):
        self.configs = {d: (config_dir / f"{d}.cfg").read_text(encoding="utf-8") for d in devices}
        self.log: list[tuple[str, str]] = []

    def running_config(self, device: str) -> str:
        return self.configs[device]

    def push(self, device: str, commands: list[str]) -> None:
        blocks = parse_running(self.configs[device])
        parent = ""
        for cmd in commands:
            self.log.append((device, cmd))
            if cmd.startswith(" "):
                blocks.setdefault(parent, []).append(cmd.strip())
            elif cmd.startswith("no interface "):
                blocks.pop(cmd[3:], None)
                parent = ""
            elif cmd.startswith("no "):
                blocks[""] = [ln for ln in blocks[""] if ln != cmd[3:]]
                parent = ""
            elif cmd.startswith("interface "):
                parent = cmd
                blocks.setdefault(parent, [])
            else:
                blocks[""].append(cmd)
                parent = ""
        out = []
        for p, children in blocks.items():
            if p:
                out.append(p)
                out += [f" {c}" for c in children]
            else:
                out += children
            out.append("!")
        self.configs[device] = "\n".join(out + ["end"])

    def show(self, device: str, command: str) -> str:
        if command != "show ip interface brief":
            raise ValueError("simulation only supports 'show ip interface brief'")
        lines = ["Interface                  IP-Address      OK? Method Status                Protocol"]
        for parent, children in parse_running(self.configs[device]).items():
            if not parent.startswith("interface "):
                continue
            ip = next((c.split()[2] for c in children if c.startswith("ip address ")), "unassigned")
            down = "shutdown" in children
            status = "administratively down" if down else "up"
            lines.append(f"{parent[10:]:<27}{ip:<16}YES manual {status:<22}{'down' if down else 'up'}")
        return "\n".join(lines)


class SshSouthbound:
    """Southbound API = SSH + CLI, the most common southbound interface on existing devices."""

    name = "ssh"

    def __init__(self, inventory: dict):
        self.inventory = inventory
        self.user = os.environ.get("IOS_USER", "netadmin")
        self.password = os.environ.get("IOS_PASSWORD", "")
        if not self.password:
            raise SystemExit("set IOS_PASSWORD in the environment for the SSH southbound driver")

    def _connect(self, device: str):
        from netmiko import ConnectHandler

        host = self.inventory["devices"][device]["host"]
        return ConnectHandler(device_type="cisco_ios", host=host, username=self.user,
                              password=self.password, secret=self.password, timeout=15)

    def running_config(self, device: str) -> str:
        with self._connect(device) as conn:
            return conn.send_command("show running-config")

    def push(self, device: str, commands: list[str]) -> None:
        with self._connect(device) as conn:
            conn.send_config_set(commands)
            conn.save_config()

    def show(self, device: str, command: str) -> str:
        with self._connect(device) as conn:
            return conn.send_command(command)


class Controller:
    def __init__(self, inventory: dict, southbound, token: str):
        self.inventory = inventory
        self.southbound = southbound
        self.token = token
        self.intent = empty_intent()
        self.deployments: list[dict] = []
        self.lock = threading.Lock()

    def deploy(self, dry_run: bool) -> dict:
        with self.lock:
            intent = copy.deepcopy(self.intent)
            result = {"id": len(self.deployments) + 1, "dry_run": dry_run,
                      "started": datetime.now(timezone.utc).isoformat(timespec="seconds"), "devices": {}}
            for device in sorted(self.inventory["devices"]):
                entry = {"commands": [], "status": "no-change"}
                try:
                    entry["commands"] = plan(device, intent, self.southbound.running_config(device))
                    if entry["commands"]:
                        entry["status"] = "planned"
                        if not dry_run:
                            print(f"[southbound:{self.southbound.name}] {device}: " + " | ".join(entry["commands"]))
                            self.southbound.push(device, entry["commands"])
                            entry["status"] = "pushed"
                except Exception as exc:  # one failed device must not hide the others
                    entry["status"] = "failed"
                    entry["error"] = str(exc)
                result["devices"][device] = entry
            self.deployments.append(result)
            return result


def make_handler(ctrl: Controller):
    class Handler(BaseHTTPRequestHandler):
        server_version = "Lab1705Controller/1.0"

        def _send(self, status: int, body=None) -> None:
            data = b"" if body is None else json.dumps(body, indent=2).encode()
            self.send_response(status)
            if body is not None:
                self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)

        def _authorised(self) -> bool:
            header = self.headers.get("Authorization", "")
            supplied = header[7:] if header.startswith("Bearer ") else ""
            if supplied and hmac.compare_digest(supplied, ctrl.token):
                return True
            self._send(401, {"error": "missing or invalid bearer token"})
            return False

        def _json_body(self):
            length = int(self.headers.get("Content-Length") or 0)
            if self.headers.get("Content-Type", "").split(";")[0] != "application/json":
                self._send(415, {"error": "Content-Type must be application/json"})
                return None
            try:
                return json.loads(self.rfile.read(length) or b"{}")
            except json.JSONDecodeError as exc:
                self._send(400, {"error": f"invalid JSON: {exc}"})
                return None

        def _route(self, method: str) -> None:
            path = self.path.split("?")[0].rstrip("/")
            if not path.startswith("/api/v1"):
                return self._send(404, {"error": "not found"})
            path = path[len("/api/v1"):]
            if method == "GET" and path == "/health":
                return self._send(200, {"status": "ok", "southbound": ctrl.southbound.name})
            if not self._authorised():
                return None
            if method == "GET" and path == "/devices":
                return self._send(200, [{"name": n, **d} for n, d in sorted(ctrl.inventory["devices"].items())])
            m = re.fullmatch(r"/devices/([A-Za-z0-9-]+)/interfaces", path)
            if method == "GET" and m:
                if m.group(1) not in ctrl.inventory["devices"]:
                    return self._send(404, {"error": f"unknown device {m.group(1)}"})
                text = ctrl.southbound.show(m.group(1), "show ip interface brief")
                return self._send(200, {"device": m.group(1), "interfaces": parse_ip_int_brief(text)})
            if method == "GET" and path == "/intent":
                return self._send(200, ctrl.intent)
            if method == "PUT" and path == "/intent/ntp":
                body = self._json_body()
                if body is None:
                    return None
                errors = validate_ntp(body)
                if errors:
                    return self._send(400, {"errors": errors})
                with ctrl.lock:
                    ctrl.intent["ntp"] = {"servers": body["servers"]}
                return self._send(200, ctrl.intent["ntp"])
            m = re.fullmatch(r"/intent/segments/([^/]+)", path)
            if m and method == "PUT":
                body = self._json_body()
                if body is None:
                    return None
                name = m.group(1)
                with ctrl.lock:
                    errors = validate_segment(name, body, ctrl.intent, ctrl.inventory)
                    if errors:
                        return self._send(400, {"errors": errors})
                    existed = name in ctrl.intent["segments"]
                    ctrl.intent["segments"][name] = {k: body[k] for k in ("device", "prefix", "loopback")}
                return self._send(200 if existed else 201, ctrl.intent["segments"][name])
            if m and method == "DELETE":
                with ctrl.lock:
                    if ctrl.intent["segments"].pop(m.group(1), None) is None:
                        return self._send(404, {"error": f"no segment {m.group(1)}"})
                return self._send(204)
            if method == "POST" and path == "/deployments":
                body = self._json_body()
                if body is None:
                    return None
                return self._send(201, ctrl.deploy(bool(body.get("dry_run", False))))
            m = re.fullmatch(r"/deployments/(\d+)", path)
            if method == "GET" and m:
                idx = int(m.group(1))
                if 1 <= idx <= len(ctrl.deployments):
                    return self._send(200, ctrl.deployments[idx - 1])
                return self._send(404, {"error": f"no deployment {idx}"})
            return self._send(405 if path in ("/devices", "/intent", "/deployments") else 404,
                              {"error": f"{method} {path} is not supported"})

        def do_GET(self):  # noqa: N802 - name required by BaseHTTPRequestHandler
            self._route("GET")

        def do_PUT(self):  # noqa: N802
            self._route("PUT")

        def do_POST(self):  # noqa: N802
            self._route("POST")

        def do_DELETE(self):  # noqa: N802
            self._route("DELETE")

    return Handler


def load_inventory(path: Path) -> dict:
    with open(path, encoding="utf-8") as fh:
        return yaml.safe_load(fh)


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--bind", default="127.0.0.1", help="address to listen on (lab: 10.0.99.100)")
    ap.add_argument("--port", type=int, default=8080)
    ap.add_argument("--southbound", choices=["ssh", "sim"], default="sim")
    ap.add_argument("--inventory", default=str(LAB / "scripts" / "inventory.yaml"))
    args = ap.parse_args()
    token = os.environ.get("CONTROLLER_TOKEN", "")
    if len(token) < 16:
        print("set CONTROLLER_TOKEN (16+ characters) - see the README, Task 3")
        return 3
    inventory = load_inventory(Path(args.inventory))
    sb = SshSouthbound(inventory) if args.southbound == "ssh" else SimulatedSouthbound(sorted(inventory["devices"]))
    server = ThreadingHTTPServer((args.bind, args.port), make_handler(Controller(inventory, sb, token)))
    print(f"controller listening on http://{args.bind}:{args.port}/api/v1 (southbound: {sb.name})")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    return 0


if __name__ == "__main__":
    sys.exit(main())
