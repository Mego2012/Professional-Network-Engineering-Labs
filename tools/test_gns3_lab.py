"""Tests for tools/gns3_lab.py: mapping, plan for every lab, REST build, console push.

The REST and console tests run against small in-process fakes, so no GNS3 server
or Cisco image is needed.
"""
from __future__ import annotations

import json
import socket
import socketserver
import sys
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parent))

import gns3_lab as g  # noqa: E402

MAPPING = g.load_mapping()
LAB_0601 = g.REPO_ROOT / "ccna/06-vlans-and-trunking/labs/ccna-lab-06-01-vlans-trunking"


# --------------------------------------------------------------------------- mapping
@pytest.mark.parametrize("naming,iface,expected", [
    ("iosv", "GigabitEthernet0/3", (3, 0)),
    ("iosv", "Gi0/0.10", (0, 0)),
    ("iosvl2", "Gi0/0", (0, 0)),
    ("iosvl2", "Gi1/2", (6, 0)),
    ("iosvl2", "GigabitEthernet3/3", (15, 0)),
    ("iosxe", "GigabitEthernet1", (0, 0)),
    ("iosxe", "Gi3", (2, 0)),
    ("iosxe", "port1", (0, 0)),
    ("cat9kv", "GigabitEthernet1/0/24", (24, 0)),
    ("cat9kv", "Gi0/0", (0, 0)),
])
def test_cisco_interface_mapping(naming, iface, expected):
    assert g.map_cisco_iface(naming, iface) == expected


@pytest.mark.parametrize("naming,iface", [("iosv", "Gi1/0"), ("iosvl2", "Gi0/4"), ("iosxe", "Gi0/1")])
def test_invalid_interface_rejected(naming, iface):
    with pytest.raises(g.PlanError):
        g.map_cisco_iface(naming, iface)


def test_every_lab_maps_to_gns3():
    plans = [g.build_plan(d, MAPPING) for d in g.all_lab_dirs()]
    assert len(plans) >= 82
    failures = {p.lab_id: p.errors for p in plans if not p.ok}
    assert failures == {}


def test_reference_lab_plan():
    plan = g.build_plan(LAB_0601, MAPPING)
    assert plan.ok
    assert plan.nodes["SW1"].cls == "iosvl2"
    assert plan.nodes["PC1"].cls == "vpcs"
    assert plan.nodes["SW1"].config.name == "SW1.cfg"
    ends = {(a.node, a.adapter, b.node, b.adapter) for a, b in plan.links}
    assert ("SW1", 0, "SW2", 0) in ends and ("SW1", 1, "PC1", 0) in ends
    initial = g.build_plan(LAB_0601, MAPPING, configs="initial")
    assert initial.nodes["SW1"].config.parent.name == "initial"


def _plan_from(tmp_path, nodes, links):
    import yaml
    (tmp_path / "lab.yaml").write_text(yaml.safe_dump({"id": "t", "title": "test lab", "nodes": nodes, "links": links}))
    return g.build_plan(tmp_path, MAPPING)


def test_switch_labels_repeat_as_separate_ports(tmp_path):
    plan = _plan_from(tmp_path, [
        {"name": "VSW", "type": "switch", "image": "Hyper-V private virtual switch"},
        {"name": "DC01", "type": "server", "image": "Windows Server 2022"},
        {"name": "SRV1", "type": "server", "image": "Windows Server 2022"},
        {"name": "HV", "type": "server", "image": "Windows Server 2022"},
    ], [{"a": "DC01:Ethernet", "b": "VSW:vlan100"}, {"a": "SRV1:Ethernet", "b": "VSW:vlan100"},
        {"a": "HV:Ethernet", "b": "VSW:trunk"}])
    assert plan.ok
    ports = plan.nodes["VSW"].switch_ports
    assert len(ports) == 3
    assert sorted(p["vlan"] for p in ports.values() if p["type"] == "access") == [100, 100]
    assert [p["type"] for p in ports.values()].count("dot1q") == 1


def test_shared_router_port_gets_segment_switch(tmp_path):
    plan = _plan_from(tmp_path, [
        {"name": "R1", "type": "router", "image": "IOSv 15.9"},
        {"name": "A", "type": "server", "image": "Windows Server 2022"},
        {"name": "B", "type": "server", "image": "Ubuntu 24.04"},
    ], [{"a": "R1:Gi0/1", "b": "A:Ethernet"}, {"a": "R1:Gi0/1", "b": "B:eth0"}])
    assert plan.ok
    assert "SEG-R1-Gi0-1" in plan.nodes
    assert len(plan.links) == 3


def test_tunnel_and_wireless_links_are_skipped(tmp_path):
    plan = _plan_from(tmp_path, [
        {"name": "R1", "type": "router", "image": "IOSv"}, {"name": "R2", "type": "router", "image": "IOSv"},
        {"name": "AP1", "type": "access-point", "image": "Catalyst 9100"},
        {"name": "L1", "type": "workstation", "image": "Windows 11"},
    ], [{"a": "R1:Tunnel10", "b": "R2:Tunnel10"}, {"a": "R1:Gi0/0", "b": "R2:Gi0/0"},
        {"a": "AP1:radio", "b": "L1:wlan0"}])
    assert plan.ok and len(plan.links) == 1 and len(plan.skipped_links) == 2


def test_duplicate_port_detected(tmp_path):
    plan = _plan_from(tmp_path, [
        {"name": "R1", "type": "router", "image": "IOSv"}, {"name": "PC1", "type": "workstation", "image": "VPCS"},
        {"name": "PC2", "type": "workstation", "image": "VPCS"},
    ], [{"a": "R1:Gi0/1", "b": "PC1:eth0"}, {"a": "R1:GigabitEthernet0/1.20", "b": "PC2:eth0"}])
    assert not plan.ok


# --------------------------------------------------------------------------- config preparation
def test_prepare_config_lines_secret_and_banner():
    text = ("!\nhostname R1\nenable secret CHANGE_ME_LAB_ONLY\nbanner motd ^C\nAuthorized # only\n^C\n"
            "interface Gi0/0\n ip address 10.0.0.1 255.255.255.0\n!\nend\n")
    lines = g.prepare_config_lines(text, "S3cret")
    assert "enable secret S3cret" in lines
    assert "end" not in lines and not any(line.startswith("!") for line in lines)
    i = lines.index(next(line for line in lines if line.startswith("banner")))
    delim = lines[i].split()[-1]
    assert delim != "^" and delim != "#" and lines[i + 2] == delim
    assert all(g.PLACEHOLDER not in line for line in lines)


# --------------------------------------------------------------------------- fake IOS console
def _strip_iac(data: bytes) -> bytes:
    out, i = bytearray(), 0
    while i < len(data):
        if data[i] == g.IAC:
            i += 3            # IAC DO/DONT/WILL/WONT <option>
            continue
        out.append(data[i])
        i += 1
    return bytes(out)


class FakeIOS(socketserver.BaseRequestHandler):
    received: list[str] = []

    def handle(self):
        s = self.request
        s.sendall(bytes([g.IAC, g.WILL, 1, g.IAC, g.WILL, 3]))   # telnet negotiation like GNS3/QEMU
        state, host, mode, banner = "boot", "Router", "", None
        buf = b""
        while True:
            data = s.recv(1024)
            if not data:
                return
            buf += _strip_iac(data)                             # drop the client's telnet replies
            while b"\r" in buf:
                raw, buf = buf.split(b"\r", 1)
                line = raw.decode().strip()
                FakeIOS.received.append(line)
                out = ""
                if state == "boot":
                    out, state = "\r\nWould you like to enter the initial configuration dialog? [yes/no]: ", "dialog"
                elif state == "dialog":
                    out, state = "\r\nPress RETURN to get started!\r\n", "user" if line == "no" else "dialog"
                elif banner is not None:
                    if banner in line:
                        banner = None
                        out = f"\r\n{host}(config)#"
                elif state == "user":
                    if line == "enable":
                        state = "priv"
                        out = f"\r\n{host}#"
                    else:
                        out = f"\r\n{host}>"
                elif state == "priv":
                    if line == "configure terminal":
                        state, mode = "conf", "config"
                        out = f"\r\n{host}(config)#"
                    elif line == "write memory":
                        out = f"\r\nBuilding configuration...\r\n[OK]\r\n{host}#"
                    else:
                        out = f"\r\n{host}#"
                else:  # configuration mode
                    if line == "end":
                        state = "priv"
                        out = f"\r\n{host}#"
                    elif line.startswith("hostname "):
                        host = line.split()[1]
                        out = f"\r\n{host}(config)#"
                    elif line.startswith("banner "):
                        delim = line.split()[2][0]
                        if line.count(delim) < 2:
                            banner = delim
                            out = "\r\nEnter TEXT message.  End with the character '%s'.\r\n" % delim
                        else:
                            out = f"\r\n{host}(config)#"
                    elif line.startswith("bogus"):
                        out = f"\r\n{line}\r\n   ^\r\n% Invalid input detected at '^' marker.\r\n\r\n{host}(config)#"
                    else:
                        mode = "config-if" if line.startswith("interface") else ("config" if not line.startswith(" ") else mode)
                        out = f"\r\n{host}({mode})#"
                if out:
                    s.sendall(out.encode())


@pytest.fixture()
def fake_console():
    FakeIOS.received = []
    server = socketserver.ThreadingTCPServer(("127.0.0.1", 0), FakeIOS)
    server.daemon_threads = True
    t = threading.Thread(target=server.serve_forever, daemon=True)
    t.start()
    yield server.server_address
    server.shutdown()
    server.server_close()


def test_push_config_over_console(fake_console, tmp_path):
    cfg = tmp_path / "R1.cfg"
    cfg.write_text("hostname R1\nenable secret CHANGE_ME_LAB_ONLY\nbanner motd ^C\nLab only\n^C\n"
                   "interface GigabitEthernet0/0\n ip address 10.0.0.1 255.255.255.0\nbogus command\n"
                   "line vty 0 4\n transport input ssh\nend\n")
    host, port = fake_console
    rejected = g.push_config(host, port, cfg, "S3cret", boot_timeout=30)
    assert rejected == ["bogus command"]                      # retried once, still invalid
    got = FakeIOS.received
    assert "no" in got and "enable" in got and "configure terminal" in got
    assert "enable secret S3cret" in got and not any(g.PLACEHOLDER in line for line in got)
    assert "crypto key generate rsa modulus 2048" in got      # because of transport input ssh
    assert got[-1] == "write memory"


def test_telnet_negotiation_is_answered(fake_console):
    host, port = fake_console
    con = g.TelnetConsole(host, port)
    con.send("\r")
    idx, out = con.read_until([g.SETUP_DIALOG], timeout=5)
    con.close()
    assert idx == 0 and "\xff" not in out


# --------------------------------------------------------------------------- fake GNS3 REST API
class FakeGNS3(BaseHTTPRequestHandler):
    calls: list[tuple[str, str, dict | None]] = []
    templates = [
        {"template_id": "t-vpcs", "name": "VPCS", "template_type": "vpcs"},
        {"template_id": "t-sw", "name": "Ethernet switch", "template_type": "ethernet_switch"},
        {"template_id": "t-l2", "name": "Cisco IOSvL2 15.2(20200924:215240)", "template_type": "qemu"},
        {"template_id": "t-v", "name": "Cisco IOSv 15.9(3)M6", "template_type": "qemu"},
    ]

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
        return json.loads(self.rfile.read(n)) if n else None

    def do_GET(self):
        FakeGNS3.calls.append(("GET", self.path, None))
        if self.path == "/v2/version":
            return self._reply(200, {"version": "2.2.61"})
        if self.path == "/v2/templates":
            return self._reply(200, self.templates)
        if self.path == "/v2/projects":
            return self._reply(200, [])
        self._reply(404, {"message": "not found"})

    def do_POST(self):
        body = self._body()
        FakeGNS3.calls.append(("POST", self.path, body))
        if self.path == "/v2/projects":
            return self._reply(201, {"project_id": "p1", "name": body["name"]})
        if "/templates/" in self.path:
            tid = self.path.rsplit("/", 1)[1]
            kind = next(t["template_type"] for t in self.templates if t["template_id"] == tid)
            n = sum(1 for c in FakeGNS3.calls if "/templates/" in c[1])
            props = {"adapters": 4} if kind == "qemu" else {}
            return self._reply(201, {"node_id": f"n{n}", "node_type": kind, "properties": props})
        return self._reply(201, {"link_id": "l"})

    def do_PUT(self):
        body = self._body()
        FakeGNS3.calls.append(("PUT", self.path, body))
        self._reply(200, {"node_id": self.path.rsplit("/", 1)[1], **body})


def test_build_project_against_fake_api():
    FakeGNS3.calls = []
    server = ThreadingHTTPServer(("127.0.0.1", 0), FakeGNS3)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    try:
        client = g.GNS3Client(f"http://127.0.0.1:{server.server_address[1]}")
        plan = g.build_plan(LAB_0601, MAPPING)
        project = g.build_project(client, plan, MAPPING, {})
    finally:
        server.shutdown()
        server.server_close()
    assert project["name"] == "ccna-lab-06-01-vlans-trunking"
    creates = [c for c in FakeGNS3.calls if c[0] == "POST" and "/templates/" in c[1]]
    links = [c for c in FakeGNS3.calls if c[0] == "POST" and c[1].endswith("/links")]
    assert len(creates) == 6 and len(links) == 5
    assert all(c[2]["compute_id"] == "local" for c in creates)
    renames = {c[2]["name"] for c in FakeGNS3.calls if c[0] == "PUT"}
    assert renames == {"SW1", "SW2", "PC1", "PC2", "PC3", "PC4"}


def test_missing_template_message():
    FakeGNS3.calls = []
    saved = FakeGNS3.templates
    FakeGNS3.templates = [t for t in saved if "IOSvL2" not in t["name"]]
    server = ThreadingHTTPServer(("127.0.0.1", 0), FakeGNS3)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    try:
        client = g.GNS3Client(f"http://127.0.0.1:{server.server_address[1]}")
        with pytest.raises(g.GNS3Error, match="iosvl2"):
            g.build_project(client, g.build_plan(LAB_0601, MAPPING), MAPPING, {})
    finally:
        FakeGNS3.templates = saved
        server.shutdown()
        server.server_close()


def test_url_scheme_enforced():
    with pytest.raises(g.GNS3Error):
        g.GNS3Client("file:///etc").get("/version")


def test_unreachable_server_reports_cleanly():
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        free_port = s.getsockname()[1]
    with pytest.raises(g.GNS3Error, match="cannot reach"):
        g.GNS3Client(f"http://127.0.0.1:{free_port}", timeout=2).get("/version")
