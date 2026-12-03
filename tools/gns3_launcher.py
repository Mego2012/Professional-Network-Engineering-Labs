#!/usr/bin/env python3
"""GNS3 Lab Launcher: a local web dashboard to run the academy labs on YOUR GNS3.

It connects to your GNS3 server, reads the templates (devices) you actually have
installed, and shows for each of the 82 labs and projects whether it can run:

  ready    every device the lab needs is installed
  adapted  runs with a substitute you have (e.g. IOU/IOL instead of IOSv): ports are
           remapped and configs get renamed interfaces automatically
  missing  a device type is not installed (the dashboard says which appliance to import)

From the browser you can build a lab, start/stop it, load the starting configs or the
full solution over the consoles, inspect node consoles, and delete it.

Run:
  pip install pyyaml
  python3 tools/gns3_launcher.py --server http://<gns3-vm-ip>:80
  -> open http://127.0.0.1:8765

Security: the dashboard listens on 127.0.0.1 only, rejects requests whose Host header is
not local, and requires a custom header on every state-changing request. Your GNS3
password and lab secret are kept in memory only, never written to disk.
"""
from __future__ import annotations

import argparse
import json
import logging
import os
import re
import threading
import time
import uuid
import webbrowser
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

import yaml

import gns3_lab as g

LOG = logging.getLogger("gns3_launcher")
STATIC = Path(__file__).with_name("launcher") / "index.html"
CONFIG_DIR = Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config")) / "academy-gns3"
REPO_URL = "https://github.com/Mego2012/Professional-Network-Engineering-Labs/blob/main/"
TRACK_ORDER = ["ccna", "ccnp-encor", "ccnp-enarsi", "windows-server", "veeam", "kaspersky", "project"]
ACTIONS = {"build", "start", "stop", "push", "delete"}


class JobLogHandler(logging.Handler):
    """Collect log records of the thread that runs a job."""

    def __init__(self, launcher: Launcher):
        super().__init__(logging.INFO)
        self.launcher = launcher

    def emit(self, record: logging.LogRecord) -> None:
        job = self.launcher.jobs.get(threading.current_thread().name)
        if job is not None:
            job["log"].append({"t": time.strftime("%H:%M:%S"), "level": record.levelname, "msg": record.getMessage()})


class Launcher:
    def __init__(self, mapping: dict, overrides_file: Path):
        self.mapping = mapping
        self.overrides_file = overrides_file
        self.overrides: dict[str, str] = {}
        if overrides_file.is_file():
            self.overrides = json.loads(overrides_file.read_text(encoding="utf-8"))
        self.client: g.GNS3Client | None = None
        self.server = ""
        self.version = ""
        self.error = ""
        self.templates: list[dict] = []
        self.jobs: dict[str, dict] = {}
        self.lock = threading.Lock()
        self.labs = self._load_labs()
        handler = JobLogHandler(self)
        for name in ("gns3_lab", "gns3_launcher"):
            logger = logging.getLogger(name)
            logger.addHandler(handler)
            if logger.getEffectiveLevel() > logging.INFO:   # job logs need INFO even without basicConfig
                logger.setLevel(logging.INFO)

    # ------------------------------------------------------------------ catalogue
    def _load_labs(self) -> dict[str, dict]:
        labs = {}
        for d in g.all_lab_dirs():
            meta = yaml.safe_load((d / "lab.yaml").read_text(encoding="utf-8"))
            plan = g.build_plan(d, self.mapping, "final")
            initial = any((d / "configs" / "initial").glob("*.cfg"))
            rel = d.relative_to(g.REPO_ROOT).as_posix()
            labs[meta["id"]] = {
                "id": meta["id"], "title": meta["title"], "track": meta["track"], "module": meta["module"],
                "difficulty": meta["difficulty"], "minutes": meta["estimated_time_minutes"],
                "path": rel, "readme": REPO_URL + rel + "/README.md",
                "nodes": len([n for n in plan.nodes.values() if n.cls not in ("skip", "?")]),
                "links": len(plan.links), "classes": sorted(g.needed_classes(plan)),
                "has_initial": initial, "has_configs": any(n.config for n in plan.nodes.values()),
                "skipped": [f"{a} <-> {b}: {why}" for a, b, why in plan.skipped_links],
                "_dir": d,
            }
        return labs

    # ------------------------------------------------------------------ server
    def connect(self, server: str, user: str | None, password: str | None) -> None:
        client = g.GNS3Client(server, user or None, password or None, timeout=15)
        version = client.get("/version")
        templates = client.get("/templates")
        with self.lock:
            self.client, self.server, self.version, self.error = client, server, version.get("version", "?"), ""
            self.templates = templates
        LOG.info("connected to GNS3 %s at %s (%d templates)", self.version, server, len(templates))

    def refresh(self) -> None:
        if self.client:
            try:
                self.templates = self.client.get("/templates")
                self.error = ""
            except g.GNS3Error as exc:
                self.error = str(exc)

    def projects(self) -> dict[str, dict]:
        if not self.client:
            return {}
        try:
            return {p["name"]: p for p in self.client.get("/projects")}
        except g.GNS3Error as exc:
            self.error = str(exc)
            return {}

    def availability(self, lab: dict) -> dict:
        if not self.client:
            return {"status": "unknown", "missing": [], "substitutions": {}}
        chosen, subs, missing = g.match_templates(self.templates, set(lab["classes"]), self.mapping, self.overrides)
        status = "missing" if missing else ("adapted" if subs else "ready")
        return {"status": status, "missing": missing, "substitutions": subs,
                "templates": {cls: t["name"] for cls, t in chosen.items()}}

    def state(self) -> dict:
        return {"connected": self.client is not None, "server": self.server, "version": self.version,
                "error": self.error, "overrides": self.overrides,
                "templates": [{"name": t["name"], "type": t.get("template_type", "?")} for t in self.templates]}

    def lab_list(self) -> list[dict]:
        projects = self.projects()
        out = []
        for lab in self.labs.values():
            item = {k: v for k, v in lab.items() if not k.startswith("_")}
            item.update(self.availability(lab))
            proj = projects.get(lab["id"])
            item["project"] = {"exists": bool(proj), "status": proj.get("status") if proj else None}
            out.append(item)
        out.sort(key=lambda x: (TRACK_ORDER.index(x["track"]) if x["track"] in TRACK_ORDER else 99, x["path"]))
        return out

    def device_classes(self) -> list[dict]:
        usage: dict[str, int] = {}
        for lab in self.labs.values():
            for cls in lab["classes"]:
                usage[cls] = usage.get(cls, 0) + 1
        rows = []
        for cls, cdef in self.mapping["classes"].items():
            chosen, subs, missing = g.match_templates(self.templates, {cls}, self.mapping, self.overrides)
            rows.append({
                "class": cls, "labs": usage.get(cls, 0), "builtin": bool(cdef.get("builtin")),
                "pattern": cdef["template"], "type": cdef.get("template_type"),
                "appliance": cdef.get("appliance", ""), "fallbacks": self.mapping.get("fallbacks", {}).get(cls, []),
                "matched": chosen[cls]["name"] if cls in chosen else None,
                "via": subs.get(cls), "override": self.overrides.get(cls),
                "installed": bool(self.client) and not missing,
            })
        rows.sort(key=lambda r: (-r["labs"], r["class"]))
        return rows

    def set_override(self, cls: str, template: str | None) -> None:
        if cls not in self.mapping["classes"]:
            raise ValueError(f"unknown device class {cls}")
        if template:
            if template not in {t["name"] for t in self.templates}:
                raise ValueError(f"template '{template}' is not installed")
            self.overrides[cls] = template
        else:
            self.overrides.pop(cls, None)
        self.overrides_file.parent.mkdir(parents=True, exist_ok=True)
        self.overrides_file.write_text(json.dumps(self.overrides, indent=2), encoding="utf-8")

    def nodes(self, lab_id: str) -> list[dict]:
        proj = self.projects().get(lab_id)
        if not proj or not self.client:
            return []
        pid = proj["project_id"]
        self.client.post(f"/projects/{pid}/open")
        host = self.client.host
        return [{"name": n["name"], "type": n["node_type"], "status": n["status"],
                 "console": f"telnet {host if n.get('console_host') in (None, '0.0.0.0', '127.0.0.1', '::') else n['console_host']} {n['console']}"  # noqa: S104,E501
                 if n.get("console") else ""}
                for n in self.client.get(f"/projects/{pid}/nodes")]

    # ------------------------------------------------------------------ jobs
    def start_job(self, lab_id: str, action: str, params: dict) -> str:
        if lab_id not in self.labs:
            raise ValueError("unknown lab")
        if action not in ACTIONS:
            raise ValueError("unknown action")
        if not self.client:
            raise ValueError("not connected to a GNS3 server")
        jid = uuid.uuid4().hex[:12]
        self.jobs[jid] = {"id": jid, "lab": lab_id, "action": action, "status": "running", "log": []}
        t = threading.Thread(target=self._run, args=(jid, lab_id, action, params), name=jid, daemon=True)
        t.start()
        return jid

    def _project_id(self, lab_id: str) -> str:
        proj = self.projects().get(lab_id)
        if not proj:
            raise g.GNS3Error("the lab is not built on this GNS3 server yet")
        return proj["project_id"]

    def _run(self, jid: str, lab_id: str, action: str, params: dict) -> None:
        job = self.jobs[jid]
        lab = self.labs[lab_id]
        configs = params.get("configs", "initial")
        if configs not in ("initial", "final", "none"):
            configs = "initial"
        secret = params.get("secret") or ""
        LOG.info("%s %s", action, lab_id)
        try:
            client = self.client
            plan = g.build_plan(lab["_dir"], self.mapping, configs)
            if action == "build":
                project = g.build_project(client, plan, self.mapping, self.overrides, replace=True)
                LOG.info("project created in GNS3: %s", project["name"])
                if params.get("start", True):
                    client.post(f"/projects/{project['project_id']}/nodes/start")
                    LOG.info("all nodes started")
                if params.get("push") and configs != "none":
                    self._push(plan, secret, params)
            elif action == "start":
                pid = self._project_id(lab_id)
                client.post(f"/projects/{pid}/open")
                client.post(f"/projects/{pid}/nodes/start")
                LOG.info("all nodes started")
            elif action == "stop":
                pid = self._project_id(lab_id)
                client.post(f"/projects/{pid}/nodes/stop")
                LOG.info("all nodes stopped")
            elif action == "push":
                self._push(plan, secret, params)
            elif action == "delete":
                client.delete(f"/projects/{self._project_id(lab_id)}")
                LOG.info("project deleted")
            job["status"] = "done"
        except (g.GNS3Error, g.PlanError, OSError, ValueError) as exc:
            LOG.error("%s", exc)
            job["status"] = "failed"
        finally:
            job["finished"] = time.strftime("%H:%M:%S")

    def _push(self, plan: g.LabPlan, secret: str, params: dict) -> None:
        if not any(n.config for n in plan.nodes.values()):
            LOG.info("this lab has no configs to load for the chosen set")
            return
        if not secret or re.search(r"\s", secret):
            raise ValueError("a lab secret (no spaces) is required to replace CHANGE_ME_LAB_ONLY")
        timeout = float(params.get("boot_timeout") or 600)
        LOG.info("waiting for devices to boot, then loading configs (up to %.0fs per device)", timeout)
        failures = g.push_project_configs(self.client, plan, plan.lab_id, secret, timeout, self.mapping, self.overrides)
        if failures:
            raise g.GNS3Error(f"{failures} device(s) could not be configured - see the messages above")
        LOG.info("all configs loaded")


# ---------------------------------------------------------------------- HTTP
class Handler(BaseHTTPRequestHandler):
    launcher: Launcher
    allowed_hosts: set[str] = set()
    server_version = "AcademyLauncher/1.0"

    def log_message(self, fmt, *args):
        LOG.debug(fmt, *args)

    def _send(self, code: int, body, ctype: str = "application/json") -> None:
        data = body if isinstance(body, bytes) else json.dumps(body).encode()
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(data)))
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("Content-Security-Policy",
                         "default-src 'self'; style-src 'self' 'unsafe-inline'; script-src 'self' 'unsafe-inline'")
        self.end_headers()
        self.wfile.write(data)

    def _host_ok(self) -> bool:
        if self.headers.get("Host", "") not in self.allowed_hosts:
            self._send(403, {"error": "forbidden host"})
            return False
        return True

    def do_GET(self):
        if not self._host_ok():
            return
        L = self.launcher
        path = self.path.split("?", 1)[0]
        try:
            if path == "/":
                return self._send(200, STATIC.read_bytes(), "text/html; charset=utf-8")
            if path == "/api/state":
                return self._send(200, L.state())
            if path == "/api/labs":
                L.refresh()
                return self._send(200, L.lab_list())
            if path == "/api/devices":
                return self._send(200, L.device_classes())
            m = re.fullmatch(r"/api/labs/([a-z0-9-]+)/nodes", path)
            if m:
                return self._send(200, L.nodes(m.group(1)))
            m = re.fullmatch(r"/api/jobs/([0-9a-f]{12})", path)
            if m and m.group(1) in L.jobs:
                return self._send(200, L.jobs[m.group(1)])
        except g.GNS3Error as exc:
            return self._send(502, {"error": str(exc)})
        self._send(404, {"error": "not found"})

    def do_POST(self):
        if not self._host_ok():
            return
        if self.headers.get("X-Academy-Launcher") != "1":
            return self._send(403, {"error": "missing launcher header"})
        try:
            length = min(int(self.headers.get("Content-Length") or 0), 65536)
            body = json.loads(self.rfile.read(length) or b"{}")
        except ValueError:
            return self._send(400, {"error": "invalid JSON"})
        L = self.launcher
        path = self.path.split("?", 1)[0]
        try:
            if path == "/api/connect":
                L.connect(str(body.get("server", "")).strip(), body.get("user"), body.get("password"))
                return self._send(200, L.state())
            if path == "/api/overrides":
                L.set_override(str(body.get("class", "")), body.get("template"))
                return self._send(200, L.device_classes())
            m = re.fullmatch(r"/api/labs/([a-z0-9-]+)/([a-z]+)", path)
            if m:
                return self._send(202, {"job": L.start_job(m.group(1), m.group(2), body)})
        except g.GNS3Error as exc:
            L.error = str(exc)
            return self._send(502, {"error": str(exc)})
        except ValueError as exc:
            return self._send(400, {"error": str(exc)})
        self._send(404, {"error": "not found"})


def make_server(launcher: Launcher, port: int) -> ThreadingHTTPServer:
    Handler.launcher = launcher
    httpd = ThreadingHTTPServer(("127.0.0.1", port), Handler)
    real = httpd.server_address[1]
    Handler.allowed_hosts = {f"127.0.0.1:{real}", f"localhost:{real}"}
    return httpd


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--server", default=os.environ.get("GNS3_SERVER", ""), help="GNS3 server URL to connect at start")
    parser.add_argument("--user", default=os.environ.get("GNS3_USER"))
    parser.add_argument("--port", type=int, default=8765, help="local dashboard port (default 8765)")
    parser.add_argument("--no-browser", action="store_true", help="do not open the browser automatically")
    parser.add_argument("--mapping", type=Path, default=g.DEFAULT_MAPPING)
    args = parser.parse_args(argv)
    logging.basicConfig(level=logging.INFO, format="%(levelname)s %(message)s")
    launcher = Launcher(g.load_mapping(args.mapping), CONFIG_DIR / "overrides.json")
    if args.server:
        try:
            launcher.connect(args.server, args.user, os.environ.get("GNS3_PASSWORD"))
        except g.GNS3Error as exc:
            launcher.error = str(exc)
            LOG.warning("%s (you can connect from the dashboard)", exc)
    httpd = make_server(launcher, args.port)
    url = f"http://127.0.0.1:{httpd.server_address[1]}/"
    print(f"GNS3 Lab Launcher running at {url}  (Ctrl+C to stop)")
    if not args.no_browser:
        webbrowser.open(url)
    try:
        httpd.serve_forever()
    except KeyboardInterrupt:
        pass
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
