#!/usr/bin/env python3
# Copy of encor-lab-17-02 scripts/controller_mock.py, renamed so both labs can be tested in one pytest run.
"""Offline teaching mock of a Catalyst Center Intent API and an SD-WAN Manager REST API.

It listens on 127.0.0.1 only, uses plain HTTP (real controllers use HTTPS), and models the
*documented flow* of both APIs (authentication, resource paths, status codes, task polling,
CSRF tokens) closely enough to practise interpreting responses. Payloads are representative:
field names follow the public API documentation, but error texts and extra fields of a real
controller differ. Never point production automation at it.

Users (password for both: env MOCK_CTRL_PASSWORD, default CHANGE_ME_LAB_ONLY)
  netops    read-write
  observer  read-only (writes return 403)

Fault injection (--faults a,b or env MOCK_FAULTS), used by the advanced lab:
  rate-limit     every 3rd authenticated Catalyst Center call returns 429 + Retry-After: 1
  expire-token   Catalyst Center tokens expire after 5 calls (then 401)
  busy-once      the first network-device list call returns 503 + Retry-After: 1
  slow-task      command-runner tasks need 3 polls before endTime appears

Run: python3 ccsd_mock.py [--port 8443] [--faults rate-limit,expire-token]
"""
from __future__ import annotations

import argparse
import base64
import itertools
import json
import os
import secrets
import threading
import uuid
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlsplit

USERS = {"netops": "rw", "observer": "ro"}
CC_DEVICES = [
    {"hostname": h, "managementIpAddress": ip, "platformId": p, "family": f, "softwareVersion": v,
     "reachabilityStatus": r, "role": role, "serialNumber": sn, "id": str(uuid.uuid5(uuid.NAMESPACE_DNS, h))}
    for h, ip, p, f, v, r, role, sn in [
        ("HQ-CORE1", "10.0.99.2", "C9500-24Y4C", "Switches and Hubs", "17.9.4", "Reachable", "CORE", "LAB0001"),
        ("HQ-DSW1", "10.0.99.3", "C9300-48P", "Switches and Hubs", "17.9.4", "Reachable", "DISTRIBUTION", "LAB0002"),
        ("HQ-ASW1", "10.0.99.21", "C9200L-24P-4G", "Switches and Hubs", "17.9.4", "Reachable", "ACCESS", "LAB0003"),
        ("HQ-ASW2", "10.0.99.22", "C9200L-24P-4G", "Switches and Hubs", "17.6.5", "Unreachable", "ACCESS", "LAB0004"),
        ("BR1-CE1", "10.1.99.1", "C8300-1N1S-6T", "Routers", "17.9.4", "Reachable", "BORDER ROUTER", "LAB0005"),
        ("BR2-CE1", "10.2.99.1", "C8300-1N1S-6T", "Routers", "17.12.2", "Reachable", "BORDER ROUTER", "LAB0006"),
        ("HQ-WLC1", "10.0.99.30", "C9800-40-K9", "Wireless Controller", "17.9.4", "Reachable", "ACCESS", "LAB0007"),
    ]
]
SDWAN_DEVICES = [
    {"deviceId": sysip, "system-ip": sysip, "host-name": h, "site-id": site, "device-type": t, "personality": pers,
     "reachability": r, "version": v, "uuid": str(uuid.uuid5(uuid.NAMESPACE_URL, h))}
    for h, sysip, site, t, pers, r, v in [
        ("vmanage1", "10.255.255.1", "1000", "vmanage", "vmanage", "reachable", "20.12.3"),
        ("vsmart1", "10.255.255.2", "1000", "vsmart", "vsmart", "reachable", "20.12.3"),
        ("vbond1", "10.255.255.3", "1000", "vbond", "vbond", "reachable", "20.12.3"),
        ("BR1-CE1", "10.255.1.1", "100", "vedge", "vedge", "reachable", "17.9.4"),
        ("BR2-CE1", "10.255.2.1", "200", "vedge", "vedge", "reachable", "17.9.4"),
        ("BR3-CE1", "10.255.3.1", "300", "vedge", "vedge", "unreachable", "17.9.4"),
    ]
]
BFD = {
    "10.255.1.1": [{"system-ip": "10.255.1.1", "site-id": "100", "src-ip": "198.51.100.10", "dst-ip": "198.51.100.20",
                    "color": "biz-internet", "state": "up", "uptime": "3:04:11:52"},
                   {"system-ip": "10.255.1.1", "site-id": "100", "src-ip": "198.51.100.10", "dst-ip": "203.0.113.30",
                    "color": "biz-internet", "state": "down", "uptime": "0:00:00:00"}],
}


class State:
    def __init__(self, faults: set[str]):
        self.faults = faults
        self.lock = threading.Lock()
        self.tokens: dict[str, dict] = {}      # Catalyst Center tokens
        self.sessions: dict[str, dict] = {}    # SD-WAN JSESSIONID -> {"user", "xsrf"}
        self.tasks: dict[str, dict] = {}
        self.files: dict[str, list] = {}
        self.site_lists: dict[str, dict] = {}
        self.counter = itertools.count(1)
        self.busy_sent = False

    def password(self) -> str:
        return os.environ.get("MOCK_CTRL_PASSWORD", "CHANGE_ME_LAB_ONLY")


class Handler(BaseHTTPRequestHandler):
    server_version = "LabControllerMock/1.0"
    state: State  # set by make_server()

    # ---------- helpers ----------
    def log_message(self, fmt, *args):  # quieter console: one line per request
        if os.environ.get("MOCK_VERBOSE"):
            super().log_message(fmt, *args)

    def send(self, code: int, body=None, headers: dict | None = None, ctype="application/json"):
        data = b"" if body is None else (body.encode() if isinstance(body, str) else json.dumps(body).encode())
        self.send_response(code)
        if body is not None:
            self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(data)))
        for k, v in (headers or {}).items():
            self.send_header(k, v)
        self.end_headers()
        self.wfile.write(data)

    def body(self) -> bytes:
        return self.rfile.read(int(self.headers.get("Content-Length") or 0))

    def json_body(self):
        try:
            return json.loads(self.body() or b"null")
        except json.JSONDecodeError as exc:
            raise ValueError(f"malformed JSON: {exc.msg} at line {exc.lineno} column {exc.colno}") from exc

    def cc_error(self, code: int, error_code: str, message: str):
        self.send(code, {"response": {"errorCode": error_code, "message": message, "detail": message},
                         "version": "1.0"})

    def vm_error(self, code: int, message: str, details: str):
        self.send(code, {"error": {"message": message, "details": details, "code": f"LAB{code}"}})

    def basic_user(self) -> str | None:
        auth = self.headers.get("Authorization", "")
        if not auth.startswith("Basic "):
            return None
        try:
            user, _, pw = base64.b64decode(auth[6:]).decode().partition(":")
        except ValueError:
            return None
        return user if user in USERS and secrets.compare_digest(pw, self.state.password()) else None

    # ---------- dispatch ----------
    def do_GET(self):
        self.route("GET")

    def do_POST(self):
        self.route("POST")

    def do_PUT(self):
        self.route("PUT")

    def do_DELETE(self):
        self.route("DELETE")

    def route(self, method: str):
        url = urlsplit(self.path)
        path, query = url.path.rstrip("/"), {k: v[-1] for k, v in parse_qs(url.query).items()}
        try:
            if path.startswith("/dna/"):
                self.catalyst_center(method, path, query)
            elif path in ("/j_security_check", "/logout") or path.startswith("/dataservice"):
                self.sdwan(method, path, query)
            else:
                self.send(404, {"error": "no such API on this mock", "path": path})
        except ValueError as exc:
            self.send(400, {"error": str(exc)})

    # ---------- Catalyst Center ----------
    def catalyst_center(self, method: str, path: str, query: dict):
        st = self.state
        if path == "/dna/system/api/v1/auth/token":
            if method != "POST":
                return self.send(405, {"error": "use POST"}, {"Allow": "POST"})
            user = self.basic_user()
            if not user:
                return self.send(401, {"error": "Authentication failed: invalid user name or password"})
            token = secrets.token_urlsafe(24)
            with st.lock:
                st.tokens[token] = {"user": user, "calls": 0}
            return self.send(200, {"Token": token})

        token = self.headers.get("X-Auth-Token", "")
        with st.lock:
            info = st.tokens.get(token)
            if info:
                info["calls"] += 1
                calls = info["calls"]
        if not info:
            return self.cc_error(401, "Unauthorized", "missing or invalid X-Auth-Token header")
        if "expire-token" in st.faults and calls > 5:
            with st.lock:
                st.tokens.pop(token, None)
            return self.cc_error(401, "Unauthorized", "token expired")
        if "rate-limit" in st.faults and calls % 3 == 0:
            return self.send(429, {"error": "rate limit exceeded"}, {"Retry-After": "1"})

        base = "/dna/intent/api/v1"
        if method == "GET" and path == f"{base}/network-device":
            if "busy-once" in st.faults and not st.busy_sent:
                st.busy_sent = True
                return self.send(503, {"error": "service temporarily unavailable"}, {"Retry-After": "1"})
            offset, limit = int(query.get("offset", 1)), int(query.get("limit", 500))
            if offset < 1 or not 1 <= limit <= 500:
                return self.cc_error(400, "Bad Request", "offset must be >= 1 and limit 1-500")
            items = [d for d in CC_DEVICES if all(d.get(k) == v for k, v in query.items() if k not in ("offset", "limit"))]
            return self.send(200, {"response": items[offset - 1: offset - 1 + limit], "version": "1.0"})
        if method == "GET" and path == f"{base}/network-device/count":
            return self.send(200, {"response": len(CC_DEVICES), "version": "1.0"})
        if method == "GET" and path.startswith(f"{base}/network-device/"):
            dev_id = path.rsplit("/", 1)[1]
            match = [d for d in CC_DEVICES if d["id"] == dev_id]
            if not match:
                return self.cc_error(404, "Not Found", f"no device with id {dev_id}")
            return self.send(200, {"response": match[0], "version": "1.0"})
        if path == f"{base}/network-device-poller/cli/read-request":
            if method != "POST":
                return self.send(405, {"error": "use POST"}, {"Allow": "POST"})
            if USERS[info["user"]] != "rw":
                return self.cc_error(403, "Forbidden", f"role of '{info['user']}' does not allow command runner")
            if self.headers.get("Content-Type", "").split(";")[0] != "application/json":
                return self.cc_error(415, "Unsupported Media Type", "Content-Type must be application/json")
            body = self.json_body()
            if not isinstance(body, dict) or not body.get("commands") or not body.get("deviceUuids"):
                return self.cc_error(400, "Bad Request", "'commands' and 'deviceUuids' are required non-empty lists")
            known = {d["id"]: d for d in CC_DEVICES}
            task_id, file_id = str(uuid.uuid4()), str(uuid.uuid4())
            st.files[file_id] = [{"deviceUuid": u, "commandResponses": {
                "SUCCESS": {c: f"{known[u]['hostname']}# {c}\n(representative output)" for c in body["commands"]},
                "FAILURE": {}, "BLACKLISTED": {}}} for u in body["deviceUuids"] if u in known]
            st.tasks[task_id] = {"polls": 0, "need": 3 if "slow-task" in st.faults else 1, "file": file_id}
            return self.send(202, {"response": {"taskId": task_id, "url": f"/api/v1/task/{task_id}"}, "version": "1.0"})
        if method == "GET" and path.startswith(f"{base}/task/"):
            task = st.tasks.get(path.rsplit("/", 1)[1])
            if not task:
                return self.cc_error(404, "Not Found", "unknown taskId")
            task["polls"] += 1
            resp = {"taskId": path.rsplit("/", 1)[1], "isError": False, "startTime": 1766400000000,
                    "progress": "CLI Runner request creation"}
            if task["polls"] >= task["need"]:
                resp.update(endTime=1766400004000, progress=json.dumps({"fileId": task["file"]}))
            return self.send(200, {"response": resp, "version": "1.0"})
        if method == "GET" and path.startswith(f"{base}/file/"):
            data = st.files.get(path.rsplit("/", 1)[1])
            return self.send(200, data) if data is not None else self.cc_error(404, "Not Found", "unknown fileId")
        return self.cc_error(404, "Not Found", f"{method} {path} is not an API resource")

    # ---------- SD-WAN Manager ----------
    def sdwan(self, method: str, path: str, query: dict):
        st = self.state
        if path == "/j_security_check" and method == "POST":
            form = {k: v[-1] for k, v in parse_qs(self.body().decode()).items()}
            user, pw = form.get("j_username", ""), form.get("j_password", "")
            if user in USERS and secrets.compare_digest(pw, st.password()):
                sid = secrets.token_hex(16)
                st.sessions[sid] = {"user": user, "xsrf": secrets.token_hex(20)}
                return self.send(200, None, {"Set-Cookie": f"JSESSIONID={sid}; Path=/; HttpOnly"})
            # failed login: 200 with an HTML login page, not 401 - scripts must check the body
            return self.send(200, "<html><head><title>Login</title></head><body>Invalid user or password</body></html>",
                             ctype="text/html")
        cookie = {k.strip(): v for k, _, v in (c.partition("=") for c in self.headers.get("Cookie", "").split(";"))}
        session = st.sessions.get(cookie.get("JSESSIONID", ""))
        if path == "/logout":
            st.sessions.pop(cookie.get("JSESSIONID", ""), None)
            return self.send(200, None)
        if not session:
            return self.vm_error(401, "Unauthorized", "no valid JSESSIONID cookie - log in with /j_security_check")
        if method == "GET" and path == "/dataservice/client/token":
            return self.send(200, session["xsrf"], ctype="text/plain")
        header = {"generatedOn": 1766400000000, "viewKeys": {}, "columns": [], "fields": []}
        if method == "GET" and path == "/dataservice/device":
            return self.send(200, {"header": header, "data": SDWAN_DEVICES})
        if method == "GET" and path == "/dataservice/device/bfd/sessions":
            if "deviceId" not in query:
                return self.vm_error(400, "Bad Request", "query parameter deviceId is required")
            return self.send(200, {"header": header, "data": BFD.get(query["deviceId"], [])})
        if path == "/dataservice/template/policy/list/site":
            if method == "GET":
                return self.send(200, {"header": header, "data": list(st.site_lists.values())})
            if method != "POST":
                return self.send(405, {"error": "use GET or POST"}, {"Allow": "GET, POST"})
            if self.headers.get("X-XSRF-TOKEN") != session["xsrf"]:
                return self.vm_error(403, "Forbidden", "missing or wrong X-XSRF-TOKEN header")
            if USERS[session["user"]] != "rw":
                return self.vm_error(403, "Forbidden", f"user '{session['user']}' has read-only access")
            body = self.json_body()
            if not isinstance(body, dict) or body.get("type") != "site" or not body.get("name") or not body.get("entries"):
                return self.vm_error(400, "Bad Request", "'name', 'type': 'site' and 'entries' are required")
            if any(s["name"] == body["name"] for s in st.site_lists.values()):
                return self.vm_error(400, "Duplicate list name", f"a site list named {body['name']} already exists")
            list_id = str(uuid.uuid4())
            st.site_lists[list_id] = {"listId": list_id, "name": body["name"], "type": "site", "entries": body["entries"]}
            return self.send(200, {"listId": list_id})
        if method == "DELETE" and path.startswith("/dataservice/template/policy/list/site/"):
            if self.headers.get("X-XSRF-TOKEN") != session["xsrf"]:
                return self.vm_error(403, "Forbidden", "missing or wrong X-XSRF-TOKEN header")
            if st.site_lists.pop(path.rsplit("/", 1)[1], None) is None:
                return self.vm_error(404, "Not Found", "no such list")
            return self.send(200, None)
        return self.vm_error(404, "Not Found", f"{method} {path} is not an API resource")


def make_server(port: int = 0, faults: set[str] | None = None) -> ThreadingHTTPServer:
    """Create (not start) a server on 127.0.0.1; port 0 picks a free port (used by the tests)."""
    handler = type("BoundHandler", (Handler,), {"state": State(faults or set())})
    return ThreadingHTTPServer(("127.0.0.1", port), handler)


def main() -> None:
    parser = argparse.ArgumentParser(description="Catalyst Center / SD-WAN Manager teaching mock (HTTP, localhost)")
    parser.add_argument("--port", type=int, default=8443)
    parser.add_argument("--faults", default=os.environ.get("MOCK_FAULTS", ""),
                        help="comma list: rate-limit, expire-token, busy-once, slow-task")
    args = parser.parse_args()
    faults = {f for f in args.faults.split(",") if f}
    server = make_server(args.port, faults)
    print(f"mock controllers on http://127.0.0.1:{server.server_address[1]}  faults={sorted(faults) or 'none'}")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        server.server_close()


if __name__ == "__main__":
    main()
