"""Northbound API tests with simulated RESTCONF/NETCONF devices - no network needed."""
from __future__ import annotations

import json
import secrets
import threading
import urllib.error
import urllib.request
from http.server import ThreadingHTTPServer

import pytest
import yaml
from mdctl import LAB, Controller, build_drivers, make_handler

TOKEN = secrets.token_urlsafe(24)


@pytest.fixture()
def api():
    inv = yaml.safe_load((LAB / "scripts" / "inventory.yaml").read_text(encoding="utf-8"))
    ctrl = Controller(inv, build_drivers(inv, sim=True, quiet=True), TOKEN)
    server = ThreadingHTTPServer(("127.0.0.1", 0), make_handler(ctrl))
    server.RequestHandlerClass.log_message = lambda *a: None
    threading.Thread(target=server.serve_forever, daemon=True).start()
    base = f"http://127.0.0.1:{server.server_address[1]}/api/v1"

    def call(method, path, body=None):
        req = urllib.request.Request(base + path, method=method,  # noqa: S310 - local test server
                                     data=None if body is None else json.dumps(body).encode())
        req.add_header("Authorization", f"Bearer {TOKEN}")
        if body is not None:
            req.add_header("Content-Type", "application/json")
        try:
            with urllib.request.urlopen(req, timeout=5) as r:  # noqa: S310 - local test server
                raw = r.read()
                return r.status, json.loads(raw) if raw else None
        except urllib.error.HTTPError as e:
            raw = e.read()
            return e.code, json.loads(raw) if raw else None

    yield call, ctrl
    server.shutdown()


def test_batch_and_deploy(api):
    call, ctrl = api
    batch = json.loads((LAB / "requests" / "batch.json").read_text(encoding="utf-8"))
    results = {r["ticket"]: call("PUT", f"/services/{r['name']}", r["service"])[0] for r in batch}
    assert [t for t, s in results.items() if s == 201] == ["CHG-601", "CHG-602", "CHG-605", "CHG-610"]
    assert all(s == 422 for t, s in results.items() if t not in ("CHG-601", "CHG-602", "CHG-605", "CHG-610"))
    status, dry = call("POST", "/deployments", {"dry_run": True})
    assert dry["devices"]["R2"]["status"] == "drift" and dry["devices"]["R2"]["southbound"] == "netconf"
    assert call("GET", "/compliance")[1]["compliant"] is False
    status, real = call("POST", "/deployments", {"dry_run": False})
    assert {d["status"] for d in real["devices"].values()} == {"applied"}
    assert call("GET", "/compliance")[1]["compliant"] is True
    ctrl.drivers["R1"].interfaces["Loopback210"]["ipv4"] = "10.1.10.99/32"   # out-of-band change
    drift = call("GET", "/compliance")[1]
    assert drift["devices"]["R1"]["operations"][0]["op"] == "update"
    assert call("DELETE", "/services/WEB")[0] == 204
    real = call("POST", "/deployments", {"dry_run": False})[1]
    assert {"op": "delete", "interface": "Loopback230"} in real["devices"]["R2"]["operations"]
