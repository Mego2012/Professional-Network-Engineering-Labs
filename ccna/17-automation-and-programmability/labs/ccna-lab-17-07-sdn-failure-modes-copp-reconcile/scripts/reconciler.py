#!/usr/bin/env python3
"""Lab 17-07 - closed-loop reconciler with a small northbound API.

Every --interval seconds, for every router that is due: read running-config (southbound SSH),
plan against intent/desired.yaml, push the plan unless the device is quarantined, verify,
and record an event. Device states: IN_SYNC, DRIFTED, UNREACHABLE (exponential backoff),
AUTH_FAILED (stop), QUARANTINED (repeated drift: report only), MAINTENANCE (skipped).

  export CONTROLLER_TOKEN=... IOS_USER=netadmin IOS_PASSWORD=...
  python3 scripts/reconciler.py --bind 10.0.99.100 --interval 60            # SSH southbound
  python3 scripts/reconciler.py --sim --interval 10                         # offline

Northbound (/api/v1, bearer token):
  GET  /status                         per-device state, failures, next attempt, last plan
  GET  /events?since=<n>               event stream (also appended to events.jsonl)
  POST /reconcile                      run one cycle now
  POST /devices/<name>/maintenance     {"enabled": true|false}
  POST /devices/<name>/release         clear AUTH_FAILED / QUARANTINED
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
from dataclasses import asdict
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

import yaml

from recon_core import QUARANTINED, DeviceState, classify_error, plan, release, transition

LAB = Path(__file__).resolve().parent.parent


class SimSouthbound:
    """Running-configs in memory (seeded from configs/initial); push appends/rebuilds text."""

    name = "sim"

    def __init__(self, devices):
        self.configs = {d: (LAB / "configs" / "initial" / f"{d}.cfg").read_text(encoding="utf-8") for d in devices}
        self.down: set[str] = set()
        self.bad_auth: set[str] = set()

    def _check(self, device):
        if device in self.bad_auth:
            raise ConnectionError("Authentication to device failed.")
        if device in self.down:
            raise ConnectionError(f"TCP connection to device failed: {device}")

    def running_config(self, device):
        self._check(device)
        return self.configs[device]

    def push(self, device, commands):
        self._check(device)
        text = self.configs[device].replace("\nend", "")
        for cmd in commands:
            if cmd.startswith("no ip access-list "):
                text = re.sub(rf"\n{re.escape(cmd[3:])}\n(?: .*\n?)*", "\n", text)
            elif cmd.startswith("no "):
                text = text.replace(f"\n{cmd[3:]}\n", "\n")
            elif cmd.startswith(" "):
                text += f"\n{cmd}"
            else:
                text = re.sub(rf"\n{re.escape(cmd)}\n(?: .*\n?)*", "\n", text) + f"\n{cmd}"
        self.configs[device] = text + "\nend\n"


class SshSouthbound:
    name = "ssh"

    def __init__(self, hosts):
        self.hosts = hosts
        self.user = os.environ.get("IOS_USER", "netadmin")
        self.password = os.environ.get("IOS_PASSWORD") or sys.exit("set IOS_PASSWORD")

    def _conn(self, device):
        from netmiko import ConnectHandler

        return ConnectHandler(device_type="cisco_ios", host=self.hosts[device], username=self.user,
                              password=self.password, secret=self.password, timeout=10, auth_timeout=10)

    def running_config(self, device):
        with self._conn(device) as c:
            return c.send_command("show running-config")

    def push(self, device, commands):
        with self._conn(device) as c:
            c.send_config_set(commands)
            c.save_config()


class Reconciler:
    def __init__(self, desired: dict, southbound, events_file: Path | None = None):
        self.desired, self.sb = desired, southbound
        self.devices = {name: DeviceState() for name in sorted(desired["devices"])}
        self.events: list[dict] = []
        self.events_file = events_file
        self.lock = threading.Lock()

    def _event(self, device, kind, detail="", now=None):
        ev = {"seq": len(self.events) + 1, "time": round(now or time.time(), 1), "device": device,
              "event": kind, "state": self.devices[device].state, "detail": detail}
        self.events.append(ev)
        if self.events_file:
            with open(self.events_file, "a", encoding="utf-8") as fh:
                fh.write(json.dumps(ev) + "\n")
        print(f"[{ev['seq']:>4}] {device:<3} {kind:<14} {ev['state']:<12} {detail}")

    def reconcile_once(self, now: float | None = None) -> None:
        now = time.time() if now is None else now
        with self.lock:
            for name, dev in self.devices.items():
                if not dev.due(now):
                    continue
                try:
                    commands = plan(self.desired, self.sb.running_config(name))
                    dev.last_plan = commands
                    if not commands:
                        if transition(dev, "in_sync", now) != QUARANTINED:
                            continue
                        self._event(name, "in-sync", "still quarantined until released", now)
                        continue
                    if not dev.may_push():
                        transition(dev, "drift", now)
                        self._event(name, "drift", f"{len(commands)} command(s), not pushed (quarantined)", now)
                        continue
                    self.sb.push(name, commands)
                    left = plan(self.desired, self.sb.running_config(name))
                    if left:
                        transition(dev, "drift", now)
                        self._event(name, "verify-failed", f"{len(left)} command(s) still pending: {left[:3]}", now)
                    else:
                        state = transition(dev, "remediated", now)
                        self._event(name, "remediated", f"{len(commands)} command(s) pushed"
                                    + (" - QUARANTINED: drifting repeatedly" if state == QUARANTINED else ""), now)
                except Exception as exc:  # southbound errors decide the next state
                    outcome = "auth_failed" if classify_error(str(exc)) == "AUTH_FAILED" else "unreachable"
                    transition(dev, outcome, now)
                    retry = f", retry in {dev.next_attempt - now:.0f} s" if outcome == "unreachable" else ""
                    self._event(name, outcome, f"{exc}{retry}", now)

    def status(self) -> dict:
        return {name: {**asdict(d), "last_plan": d.last_plan[:10]} for name, d in self.devices.items()}


def make_handler(rec: Reconciler, token: str):
    class Handler(BaseHTTPRequestHandler):
        def log_message(self, *args):
            pass

        def _send(self, status, body):
            data = json.dumps(body, indent=2).encode()
            self.send_response(status)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)

        def _ok(self):
            auth = self.headers.get("Authorization", "")
            if auth.startswith("Bearer ") and hmac.compare_digest(auth[7:], token):
                return True
            self._send(401, {"error": "missing or invalid bearer token"})
            return False

        def do_GET(self):  # noqa: N802
            if not self._ok():
                return
            path, _, query = self.path.partition("?")
            if path == "/api/v1/status":
                return self._send(200, rec.status())
            if path == "/api/v1/events":
                since = int(re.search(r"since=(\d+)", query).group(1)) if "since=" in query else 0
                return self._send(200, [e for e in rec.events if e["seq"] > since])
            return self._send(404, {"error": "not found"})

        def do_POST(self):  # noqa: N802
            if not self._ok():
                return
            length = int(self.headers.get("Content-Length") or 0)
            body = json.loads(self.rfile.read(length) or b"{}") if length else {}
            if self.path == "/api/v1/reconcile":
                rec.reconcile_once()
                return self._send(200, rec.status())
            m = re.fullmatch(r"/api/v1/devices/([A-Za-z0-9-]+)/(maintenance|release)", self.path)
            if not m or m.group(1) not in rec.devices:
                return self._send(404, {"error": "unknown device or action"})
            dev = rec.devices[m.group(1)]
            with rec.lock:
                if m.group(2) == "maintenance":
                    dev.maintenance = bool(body.get("enabled"))
                    rec._event(m.group(1), "maintenance", "on" if dev.maintenance else "off")
                else:
                    release(dev)
                    rec._event(m.group(1), "released", "operator cleared the hold")
            return self._send(200, rec.status()[m.group(1)])

    return Handler


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--bind", default="127.0.0.1")
    ap.add_argument("--port", type=int, default=8080)
    ap.add_argument("--interval", type=int, default=60)
    ap.add_argument("--desired", default=str(LAB / "intent" / "desired.yaml"))
    ap.add_argument("--sim", action="store_true")
    args = ap.parse_args()
    token = os.environ.get("CONTROLLER_TOKEN", "")
    if len(token) < 16:
        print("set CONTROLLER_TOKEN (16+ characters)")
        return 3
    with open(args.desired, encoding="utf-8") as fh:
        desired = yaml.safe_load(fh)
    hosts = {n: d["host"] for n, d in desired["devices"].items()}
    sb = SimSouthbound(sorted(hosts)) if args.sim else SshSouthbound(hosts)
    rec = Reconciler(desired, sb, LAB / "events.jsonl")
    server = ThreadingHTTPServer((args.bind, args.port), make_handler(rec, token))
    threading.Thread(target=server.serve_forever, daemon=True).start()
    print(f"reconciler: southbound={sb.name}, interval={args.interval}s, API http://{args.bind}:{args.port}/api/v1")
    try:
        while True:
            rec.reconcile_once()
            time.sleep(args.interval)
    except KeyboardInterrupt:
        server.shutdown()
    return 0


if __name__ == "__main__":
    sys.exit(main())
