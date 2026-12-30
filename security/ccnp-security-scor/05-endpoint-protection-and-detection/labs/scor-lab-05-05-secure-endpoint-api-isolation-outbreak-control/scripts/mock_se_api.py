#!/usr/bin/env python3
"""Local mock of the Secure Endpoint v1 calls used by se_api.py (synthetic data, lab 05-05).

Paging: /v1/events returns 2 items per page with metadata.links.next. Isolation: unisolated -> isolated.
Run: python3 mock_se_api.py 8097   (any client id / API key pair given to serve() is accepted)
"""
from __future__ import annotations

import base64
import json
import sys
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlparse

EICAR = "275a021bbfb6489e54d471899f7db9d1663fc695ec2fe2a2c4538aabf651fd0f"
LOADER = "1" * 64
TYPES = [{"id": 1001, "name": "Threat Detected"}, {"id": 1002, "name": "Threat Quarantined"},
         {"id": 1003, "name": "Executed Malware"}, {"id": 1004, "name": "Quarantine Failure"},
         {"id": 1005, "name": "Retrospective Detection"}]
TYPE_NAME = {t["id"]: t["name"] for t in TYPES}


def ev(i: int, t: int, host: str, sha: str, date: str) -> dict:
    return {"id": i, "event_type_id": t, "event_type": TYPE_NAME[t], "date": date,
            "computer": {"hostname": host, "connector_guid": f"guid-{host.lower()}"},
            "file": {"file_name": "x", "identity": {"sha256": sha}}}


EVENTS = [ev(1, 1001, "WS-PROTECT-01", EICAR, "2026-12-30T09:00:05+00:00"),
          ev(2, 1002, "WS-PROTECT-01", EICAR, "2026-12-30T09:00:05+00:00"),
          ev(3, 1001, "WS-AUDIT-07", EICAR, "2026-12-30T09:10:41+00:00"),
          ev(4, 1003, "WS-AUDIT-07", EICAR, "2026-12-30T09:12:02+00:00"),
          ev(5, 1004, "WS-FIN-22", LOADER, "2026-12-30T10:40:00+00:00"),
          ev(6, 1005, "WS-PROTECT-03", LOADER, "2026-12-30T11:30:00+00:00")]


class State:
    def __init__(self) -> None:
        self.isolation = {e["computer"]["connector_guid"]: "not_isolated" for e in EVENTS}
        self.isolation["guid-ws-fin-22"] = "isolated"
        self.scd = {"guid-scd-1": {"name": "LAB-SOC-BLOCK", "files": []}}
        self.isolate_calls = 0


def make(st: State, cid: str, key: str):
    expected = "Basic " + base64.b64encode(f"{cid}:{key}".encode()).decode()

    class H(BaseHTTPRequestHandler):
        def log_message(self, *a) -> None:
            pass

        def _send(self, code: int, body: object) -> None:
            raw = json.dumps(body).encode()
            self.send_response(code)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(raw)))
            self.end_headers()
            self.wfile.write(raw)

        def _route(self, method: str) -> None:
            if self.headers.get("Authorization") != expected:
                return self._send(401, {"errors": [{"error_code": 401, "description": "Unauthorized"}]})
            u = urlparse(self.path)
            q = parse_qs(u.query)
            p = u.path.rstrip("/").split("/")[1:]
            if method == "GET" and u.path == "/v1/event_types":
                return self._send(200, {"data": TYPES})
            if method == "GET" and u.path == "/v1/events":
                wanted = {int(x) for x in q.get("event_type[]", [])}
                rows = [e for e in EVENTS if not wanted or e["event_type_id"] in wanted]
                rows = [e for e in rows if e["date"] >= q.get("start_date", [""])[0]]
                off = int(q.get("offset", ["0"])[0])
                page = rows[off:off + 2]
                links = {}
                if off + 2 < len(rows):
                    nq = [f"event_type[]={i}" for i in sorted(wanted)] + [f"start_date={q.get('start_date', [''])[0]}",
                                                                           f"offset={off + 2}"]
                    links["next"] = f"http://{self.headers['Host']}/v1/events?" + "&".join(nq)
                return self._send(200, {"metadata": {"links": links, "results": {"total": len(rows)}}, "data": page})
            if method == "GET" and u.path == "/v1/computers":
                hn = q.get("hostname[]", [""])[0]
                guid = f"guid-{hn.lower()}"
                return self._send(200, {"data": [{"hostname": hn, "connector_guid": guid}] if guid in st.isolation else []})
            if len(p) == 4 and p[:2] == ["v1", "computers"] and p[3] == "isolation":
                guid = p[2]
                if guid not in st.isolation:
                    return self._send(404, {"errors": [{"description": "computer not found"}]})
                if method == "PUT":
                    st.isolate_calls += 1
                    st.isolation[guid] = "pending_start"
                elif method == "DELETE":
                    st.isolation[guid] = "pending_stop"
                return self._send(200, {"data": {"status": st.isolation[guid]}})
            if method == "GET" and u.path == "/v1/file_lists/simple_custom_detections":
                return self._send(200, {"data": [{"guid": g, "name": v["name"]} for g, v in st.scd.items()]})
            if method == "POST" and len(p) == 5 and p[:2] == ["v1", "file_lists"] and p[3] == "files":
                fl = st.scd.get(p[2])
                if fl is None:
                    return self._send(404, {"errors": [{"description": "list not found"}]})
                if p[4] not in fl["files"]:
                    fl["files"].append(p[4])
                return self._send(201, {"data": {"sha256": p[4]}})
            return self._send(404, {"errors": [{"description": "not found"}]})

        def do_GET(self) -> None:
            self._route("GET")

        def do_PUT(self) -> None:
            self.rfile.read(int(self.headers.get("Content-Length", 0)))
            self._route("PUT")

        def do_DELETE(self) -> None:
            self.rfile.read(int(self.headers.get("Content-Length", 0)))
            self._route("DELETE")

        def do_POST(self) -> None:
            self.rfile.read(int(self.headers.get("Content-Length", 0)))
            self._route("POST")

    return H


def serve(port: int = 0, cid: str = "lab-client", key: str = "lab-key") -> tuple[ThreadingHTTPServer, State]:
    st = State()
    srv = ThreadingHTTPServer(("127.0.0.1", port), make(st, cid, key))
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    return srv, st


if __name__ == "__main__":
    s, _ = serve(int(sys.argv[1]) if len(sys.argv) > 1 else 8097)
    print(f"mock Secure Endpoint API on http://127.0.0.1:{s.server_address[1]}")
    try:
        threading.Event().wait()
    except KeyboardInterrupt:
        s.shutdown()
