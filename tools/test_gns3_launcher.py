"""Tests for the GNS3 Lab Launcher and the IOU/IOL fallback in gns3_lab."""
from __future__ import annotations

import http.client
import json
import sys
import threading
import time
from http.server import ThreadingHTTPServer
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parent))

import gns3_lab as g  # noqa: E402
import gns3_launcher as gl  # noqa: E402
import test_gns3_lab as fakes  # noqa: E402

MAPPING = g.load_mapping()
IOU_TEMPLATES = [
    {"template_id": "t-vpcs", "name": "VPCS", "template_type": "vpcs"},
    {"template_id": "t-sw", "name": "Ethernet switch", "template_type": "ethernet_switch"},
    {"template_id": "t-l3", "name": "Cisco IOU L3 15.5.2T", "template_type": "iou"},
    {"template_id": "t-l2", "name": "Cisco IOU L2 15.1a", "template_type": "iou"},
]


# --------------------------------------------------------------------------- fallback logic
def test_fallback_to_iou_when_iosv_missing():
    chosen, subs, missing = g.match_templates(IOU_TEMPLATES, {"iosv", "iosvl2", "vpcs"}, MAPPING, {})
    assert missing == []
    assert subs == {"iosv": "iou-l3", "iosvl2": "iou-l2"}
    assert chosen["iosv"]["name"].startswith("Cisco IOU L3") and chosen["iosvl2"]["name"].startswith("Cisco IOU L2")


def test_primary_template_preferred_over_fallback():
    templates = IOU_TEMPLATES + [{"template_id": "t-v", "name": "Cisco IOSv 15.9(3)M6", "template_type": "qemu"}]
    _, subs, _ = g.match_templates(templates, {"iosv"}, MAPPING, {})
    assert subs == {}


def test_missing_class_reported():
    _, _, missing = g.match_templates(IOU_TEMPLATES, {"windows-server", "iosv"}, MAPPING, {})
    assert missing == ["windows-server"]


def test_override_must_match_exactly():
    templates = IOU_TEMPLATES + [{"template_id": "x", "name": "My Router", "template_type": "qemu"}]
    chosen, subs, _ = g.match_templates(templates, {"iosv"}, MAPPING, {"iosv": "My Router"})
    assert chosen["iosv"]["name"] == "My Router" and subs == {}


@pytest.mark.parametrize("src,dst,before,after", [
    ("iosv", "iou", "interface GigabitEthernet0/5", "interface Ethernet1/1"),
    ("iosvl2", "iou", "interface range GigabitEthernet0/3, GigabitEthernet1/0 - 3", "interface range Ethernet0/3, Ethernet1/0 - 3"),
    ("iosxe", "iosv", "interface GigabitEthernet2", "interface GigabitEthernet0/1"),
    ("cat9kv", "iosvl2", "interface GigabitEthernet1/0/6", "interface GigabitEthernet1/2"),
])
def test_convert_interfaces(src, dst, before, after):
    assert g.convert_interfaces(before, src, dst) == after


def test_iou_slot_to_gns3_port():
    assert g.slot_port("iou", 0) == (0, 0)
    assert g.slot_port("iou", 5) == (1, 1)
    assert g.slot_port("iosv", 5) == (5, 0)


# --------------------------------------------------------------------------- launcher against a fake GNS3
@pytest.fixture()
def fake_gns3():
    fakes.FakeGNS3.calls = []
    saved = fakes.FakeGNS3.templates
    fakes.FakeGNS3.templates = IOU_TEMPLATES
    server = ThreadingHTTPServer(("127.0.0.1", 0), fakes.FakeGNS3)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    yield f"http://127.0.0.1:{server.server_address[1]}"
    fakes.FakeGNS3.templates = saved
    server.shutdown()
    server.server_close()


@pytest.fixture()
def launcher(tmp_path, fake_gns3):
    lau = gl.Launcher(MAPPING, tmp_path / "overrides.json")
    lau.connect(fake_gns3, None, None)
    httpd = gl.make_server(lau, 0)
    threading.Thread(target=httpd.serve_forever, daemon=True).start()
    yield lau, httpd.server_address[1]
    httpd.shutdown()
    httpd.server_close()


def _req(port, method, path, body=None, headers=None, host=None):
    conn = http.client.HTTPConnection("127.0.0.1", port, timeout=10)
    h = {"Host": host or f"127.0.0.1:{port}", "Content-Type": "application/json"}
    h.update(headers or {})
    conn.request(method, path, json.dumps(body) if body is not None else None, h)
    resp = conn.getresponse()
    data = resp.read()
    conn.close()
    return resp.status, (json.loads(data) if data and resp.getheader("Content-Type", "").startswith("application/json") else data)


def test_catalogue_has_every_lab(tmp_path):
    lau = gl.Launcher(MAPPING, tmp_path / "o.json")
    assert len(lau.labs) == len(g.all_lab_dirs()) >= 82
    assert all(item["status"] == "unknown" for item in lau.lab_list())


def test_lab_statuses_with_iou_only(launcher):
    lau, _ = launcher
    labs = {lab["id"]: lab for lab in lau.lab_list()}
    assert labs["ccna-lab-10-01-single-area-ospfv2"]["status"] == "adapted"
    assert labs["win-lab-02-01-first-domain-controller"]["status"] == "missing"
    assert "windows-server" in labs["win-lab-02-01-first-domain-controller"]["missing"]


def test_index_and_security(launcher):
    _, port = launcher
    status, body = _req(port, "GET", "/")
    assert status == 200 and b"GNS3 Lab Launcher" in body
    assert _req(port, "GET", "/api/state", host="evil.example:80")[0] == 403          # DNS-rebinding guard
    assert _req(port, "POST", "/api/labs/ccna-lab-06-01-vlans-trunking/build", {})[0] == 403  # missing header
    hdr = {"X-Academy-Launcher": "1"}
    assert _req(port, "POST", "/api/labs/not-a-lab/build", {}, hdr)[0] == 400
    assert _req(port, "POST", "/api/labs/ccna-lab-06-01-vlans-trunking/rm", {}, hdr)[0] == 400


def test_override_rejects_unknown_template(launcher):
    _, port = launcher
    hdr = {"X-Academy-Launcher": "1"}
    assert _req(port, "POST", "/api/overrides", {"class": "iosv", "template": "Not Installed"}, hdr)[0] == 400
    status, rows = _req(port, "POST", "/api/overrides", {"class": "iosv", "template": "Cisco IOU L3 15.5.2T"}, hdr)
    assert status == 200 and next(r for r in rows if r["class"] == "iosv")["override"] == "Cisco IOU L3 15.5.2T"


def test_build_job_through_api(launcher):
    _, port = launcher
    hdr = {"X-Academy-Launcher": "1"}
    status, body = _req(port, "POST", "/api/labs/ccna-lab-06-01-vlans-trunking/build",
                        {"configs": "none", "start": False}, hdr)
    assert status == 202
    for _ in range(100):
        _, job = _req(port, "GET", f"/api/jobs/{body['job']}")
        if job["status"] != "running":
            break
        time.sleep(0.05)
    assert job["status"] == "done", job["log"]
    msgs = "\n".join(r["msg"] for r in job["log"])
    assert "iosvl2 as iou-l2" in msgs
    links = [c for c in fakes.FakeGNS3.calls if c[0] == "POST" and c[1].endswith("/links")]
    assert len(links) == 5
    # SW1 Gi0/0 (slot 0) -> IOU adapter 0 port 0; SW1 Gi0/1 (slot 1) -> IOU adapter 0 port 1
    ports = sorted((e["adapter_number"], e["port_number"]) for c in links for e in c[2]["nodes"])
    assert (0, 1) in ports and (0, 2) in ports


def test_push_requires_secret(launcher):
    lau, port = launcher
    hdr = {"X-Academy-Launcher": "1"}
    _, body = _req(port, "POST", "/api/labs/ccna-lab-06-01-vlans-trunking/push", {"configs": "final"}, hdr)
    for _ in range(100):
        _, job = _req(port, "GET", f"/api/jobs/{body['job']}")
        if job["status"] != "running":
            break
        time.sleep(0.05)
    assert job["status"] == "failed"
    assert any("secret" in r["msg"] for r in job["log"])
