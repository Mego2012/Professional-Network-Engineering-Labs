"""Northbound API tests against the simulated southbound - no device and no network needed."""
from __future__ import annotations

import json
import secrets
import threading
import urllib.error
import urllib.request
from http.server import ThreadingHTTPServer

import pytest
from controller import LAB, Controller, SimulatedSouthbound, load_inventory, make_handler

TOKEN = secrets.token_urlsafe(24)  # random per test run, never stored


@pytest.fixture()
def api():
    inv = load_inventory(LAB / "scripts" / "inventory.yaml")
    ctrl = Controller(inv, SimulatedSouthbound(sorted(inv["devices"])), TOKEN)
    server = ThreadingHTTPServer(("127.0.0.1", 0), make_handler(ctrl))
    threading.Thread(target=server.serve_forever, daemon=True).start()
    base = f"http://127.0.0.1:{server.server_address[1]}/api/v1"

    def call(method, path, body=None, token=TOKEN):
        data = None if body is None else json.dumps(body).encode()
        req = urllib.request.Request(base + path, data=data, method=method)  # noqa: S310 - http://127.0.0.1 only
        if token:
            req.add_header("Authorization", f"Bearer {token}")
        if body is not None:
            req.add_header("Content-Type", "application/json")
        try:
            with urllib.request.urlopen(req, timeout=5) as resp:  # noqa: S310 - local test server
                raw = resp.read()
                return resp.status, json.loads(raw) if raw else None
        except urllib.error.HTTPError as err:
            raw = err.read()
            return err.code, json.loads(raw) if raw else None

    yield call, ctrl
    server.shutdown()


def test_auth_required(api):
    call, _ = api
    assert call("GET", "/health", token=None)[0] == 200
    assert call("GET", "/devices", token=None)[0] == 401
    assert call("GET", "/devices", token=TOKEN[::-1])[0] == 401
    status, body = call("GET", "/devices")
    assert status == 200 and [d["name"] for d in body] == ["R1", "R2"]


def test_intent_deploy_idempotent(api):
    call, ctrl = api
    assert call("PUT", "/intent/ntp", {"servers": ["10.0.99.123"]})[0] == 200
    assert call("PUT", "/intent/segments/APP", {"device": "R2", "prefix": "10.0.30.0/24", "loopback": 30})[0] == 201
    assert call("PUT", "/intent/segments/APP", {"device": "R2", "prefix": "10.0.30.0/24", "loopback": 30})[0] == 200
    status, errors = call("PUT", "/intent/segments/BAD", {"device": "R2", "prefix": "10.0.99.0/24", "loopback": 31})
    assert status == 400 and "reserved" in errors["errors"][0]
    status, dry = call("POST", "/deployments", {"dry_run": True})
    assert status == 201 and dry["devices"]["R2"]["status"] == "planned"
    assert ctrl.southbound.log == []                       # dry run pushes nothing
    status, real = call("POST", "/deployments", {"dry_run": False})
    assert real["devices"]["R1"]["status"] == "pushed"
    assert ("R2", "interface Loopback30") in ctrl.southbound.log
    status, again = call("POST", "/deployments", {"dry_run": False})
    assert {d["status"] for d in again["devices"].values()} == {"no-change"}
    status, ifaces = call("GET", "/devices/R2/interfaces")
    assert any(i["interface"] == "Loopback30" and i["ipv4"] == "10.0.30.1" for i in ifaces["interfaces"])
    assert call("GET", "/deployments/2")[1]["id"] == 2
    assert call("DELETE", "/intent/segments/APP")[0] == 204
    assert call("DELETE", "/intent/segments/APP")[0] == 404


def test_bad_requests(api):
    call, _ = api
    assert call("GET", "/devices/R9/interfaces")[0] == 404
    assert call("PUT", "/intent/ntp", {"servers": "10.0.99.123"})[0] == 400
    assert call("GET", "/nothing")[0] == 404
