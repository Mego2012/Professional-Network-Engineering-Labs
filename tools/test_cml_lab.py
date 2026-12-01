"""Tests for tools/cml_lab.py: topology generation for every lab, IOL renaming, REST import."""
from __future__ import annotations

import json
import sys
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

import pytest
import yaml

sys.path.insert(0, str(Path(__file__).resolve().parent))

import cml_lab as c  # noqa: E402
import gns3_lab as g  # noqa: E402

MAPPING = g.load_mapping()
DEFS = c.load_definitions()
LAB_0601 = g.REPO_ROOT / "ccna/06-vlans-and-trunking/labs/ccna-lab-06-01-vlans-trunking"
# Keys seen on every node in the topology files published in CiscoDevNet/cml-community
NODE_KEYS = {"boot_disk_size", "configuration", "cpu_limit", "cpus", "data_volume", "hide_links", "id",
             "label", "node_definition", "ram", "tags", "x", "y", "interfaces"}


def _check_topology(doc: dict) -> None:
    assert set(doc) == {"lab", "nodes", "links"}
    assert doc["lab"]["version"] == c.TOPOLOGY_VERSION
    ifaces = {}
    for node in doc["nodes"]:
        assert set(node) == NODE_KEYS
        ids = [i["id"] for i in node["interfaces"]]
        assert len(ids) == len(set(ids))
        slots = [i["slot"] for i in node["interfaces"] if i["type"] == "physical"]
        assert slots == list(range(len(slots))), node["label"]      # contiguous 0-based slots
        ifaces[node["id"]] = set(ids)
    used = set()
    for link in doc["links"]:
        assert link["i1"] in ifaces[link["n1"]] and link["i2"] in ifaces[link["n2"]]
        for end in ((link["n1"], link["i1"]), (link["n2"], link["i2"])):
            assert end not in used, f"interface used twice: {end}"
            used.add(end)


@pytest.mark.parametrize("profile", ["standard", "free"])
def test_every_lab_exports_valid_topology(profile):
    dirs = g.all_lab_dirs()
    assert len(dirs) >= 82
    for d in dirs:
        doc, _ = c.topology(g.build_plan(d, MAPPING, "final"), DEFS, profile)
        _check_topology(doc)
        assert yaml.safe_load(c.dump(doc)) == doc          # round-trips as YAML


def test_reference_lab_standard_profile():
    doc, _ = c.topology(g.build_plan(LAB_0601, MAPPING, "initial"), DEFS, "standard")
    sw1 = next(n for n in doc["nodes"] if n["label"] == "SW1")
    assert sw1["node_definition"] == "iosvl2"
    assert sw1["interfaces"][0] == {"id": "i0", "label": "Loopback0", "type": "loopback"}
    assert sw1["interfaces"][1]["label"] == "GigabitEthernet0/0"
    assert "hostname SW1" in sw1["configuration"]
    assert len(doc["links"]) == 5


def test_free_profile_renames_interfaces():
    doc, _ = c.topology(g.build_plan(LAB_0601, MAPPING, "final"), DEFS, "free")
    sw1 = next(n for n in doc["nodes"] if n["label"] == "SW1")
    assert sw1["node_definition"] == "ioll2-xe"
    assert "interface Ethernet0/0" in sw1["configuration"]
    assert "interface range Ethernet0/3, Ethernet1/0 - 3" in sw1["configuration"]
    assert "interface GigabitEthernet" not in sw1["configuration"]


@pytest.mark.parametrize("scheme,before,after", [
    ("iosv", "interface GigabitEthernet0/5\n ip ospf 1 area 0", "interface Ethernet1/1\n ip ospf 1 area 0"),
    ("iosv", "ip route 0.0.0.0 0.0.0.0 Gi0/0 203.0.113.1", "ip route 0.0.0.0 0.0.0.0 Ethernet0/0 203.0.113.1"),
    ("iosv", "interface GigabitEthernet0/1.20", "interface Ethernet0/1.20"),
    ("iosvl2", "interface GigabitEthernet2/3", "interface Ethernet2/3"),
    ("iosxe", "interface GigabitEthernet1\n ip nat outside", "interface Ethernet0/0\n ip nat outside"),
    ("iosxe", "interface GigabitEthernet6", "interface Ethernet1/1"),
    ("cat9kv", "interface GigabitEthernet1/0/24", "interface Ethernet6/0"),
])
def test_iol_rename(scheme, before, after):
    assert c.rename_interfaces_for_iol(before, scheme) == after


def test_multi_vlan_virtual_switch_becomes_l2_image(tmp_path):
    (tmp_path / "lab.yaml").write_text(yaml.safe_dump({"id": "t", "title": "test lab", "nodes": [
        {"name": "VSW", "type": "switch", "image": "Hyper-V private virtual switch"},
        {"name": "A", "type": "server", "image": "Windows Server 2022"},
        {"name": "B", "type": "server", "image": "Windows Server 2022"},
    ], "links": [{"a": "A:Ethernet", "b": "VSW:vlan100"}, {"a": "B:Ethernet", "b": "VSW:vlan101"}]}))
    doc, notes = c.topology(g.build_plan(tmp_path, MAPPING), DEFS, "standard")
    vsw = next(n for n in doc["nodes"] if n["label"] == "VSW")
    assert vsw["node_definition"] == "iosvl2" and notes
    assert "switchport access vlan 100" in vsw["configuration"]
    assert "switchport access vlan 101" in vsw["configuration"]


def test_secret_substitution_only_when_requested():
    plan = g.build_plan(LAB_0601, MAPPING, "final")
    doc, _ = c.topology(plan, DEFS, "standard")
    assert any(g.PLACEHOLDER in n["configuration"] for n in doc["nodes"])
    doc, _ = c.topology(plan, DEFS, "standard", secret="example-lab-value")  # noqa: S106 - test value
    assert not any(g.PLACEHOLDER in n["configuration"] for n in doc["nodes"])


# --------------------------------------------------------------------------- fake CML REST API
class FakeCML(BaseHTTPRequestHandler):
    calls: list = []
    defs = ["iosv", "iosvl2", "alpine", "unmanaged_switch", "external_connector"]

    def log_message(self, *args):
        pass

    def _reply(self, code, body):
        data = json.dumps(body).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def _body(self):
        n = int(self.headers.get("Content-Length") or 0)
        return self.rfile.read(n) if n else b""

    def do_POST(self):
        body = self._body()
        FakeCML.calls.append(("POST", self.path, self.headers.get("Content-Type"),
                              self.headers.get("Authorization"), body))
        if self.path == "/api/v0/authenticate":
            creds = json.loads(body)
            ok = creds["password"] == "pw"  # noqa: S105 - fake server test credential
            return self._reply(200, "jwt-token") if ok else self._reply(401, "bad")
        if self.path.startswith("/api/v0/import"):
            return self._reply(200, {"id": "lab-123", "warnings": []})
        self._reply(404, {})

    def do_GET(self):
        FakeCML.calls.append(("GET", self.path, None, self.headers.get("Authorization"), b""))
        if self.path == "/api/v0/node_definitions":
            return self._reply(200, [{"id": d} for d in self.defs])
        self._reply(404, {})

    def do_PUT(self):
        FakeCML.calls.append(("PUT", self.path, None, self.headers.get("Authorization"), self._body()))
        self._reply(204, None)


@pytest.fixture()
def fake_cml(monkeypatch):
    FakeCML.calls = []
    server = ThreadingHTTPServer(("127.0.0.1", 0), FakeCML)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    monkeypatch.setenv("CML_PASSWORD", "pw")
    monkeypatch.setenv("LAB_SECRET", "S3cret")
    yield f"http://127.0.0.1:{server.server_address[1]}"
    server.shutdown()
    server.server_close()


def test_import_flow(fake_cml):
    rc = c.main(["import", str(LAB_0601), "--server", fake_cml, "--user", "admin", "--start", "--configs", "final"])
    assert rc == 0
    paths = [(m, p.split("?")[0]) for m, p, *_ in FakeCML.calls]
    assert paths == [("POST", "/api/v0/authenticate"), ("GET", "/api/v0/node_definitions"),
                     ("POST", "/api/v0/import"), ("PUT", "/api/v0/labs/lab-123/start")]
    _, path, ctype, auth, body = FakeCML.calls[2]
    assert "title=ccna-lab-06-01-vlans-trunking" in path and auth == "Bearer jwt-token"
    doc = yaml.safe_load(body)
    _check_topology(doc)
    assert not any(g.PLACEHOLDER in n["configuration"] for n in doc["nodes"])


def test_import_stops_when_node_definition_missing(fake_cml):
    rc = c.main(["import", str(LAB_0601), "--server", fake_cml, "--profile", "free"])
    assert rc == 1                                           # ioll2-xe not on the fake server
    assert not any(p.startswith("/api/v0/import") for _, p, *_ in FakeCML.calls)


def test_export_writes_file(tmp_path):
    assert c.main(["export", str(LAB_0601), "-o", str(tmp_path)]) == 0
    doc = yaml.safe_load((tmp_path / "ccna-lab-06-01-vlans-trunking.cml.yaml").read_text())
    _check_topology(doc)
