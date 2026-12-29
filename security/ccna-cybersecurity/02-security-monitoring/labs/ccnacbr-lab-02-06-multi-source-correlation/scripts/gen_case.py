#!/usr/bin/env python3
"""Generate the synthetic evidence set for lab 02-06 (case CORP-2026-1207).

Writes into OUTDIR one file per data source, each in its own native-looking format and with the
deliberate collection faults described in the lab (time zone, sampling, NAT log gap, proxy bypass):

  email-gateway.log   key=value verdicts (UTC)
  proxy-access.log    Squid native format, epoch seconds (UTC)
  ngfw-events.csv     application/user/file verdicts (UTC)
  fw-nat.log          stateful firewall + NAT translation syslog in LOCAL time (UTC+3, no zone in the line)
  edge-flows.csv      NetFlow export from the Internet edge, sampled 1:10 (outside, post-NAT addresses)
  lb-access.log       load-balancer (HAProxy-style) log with client IP and X-Forwarded-For
  web-access.log      back-end web server log (sees only the load balancer as client)
  eve-alerts.json     IDS alert data (Suricata EVE-style, one JSON object per line, UTC)
  inside.pcap         full packet capture from the inside sensor for the 2 minutes around the download

All names use example domains and addresses are RFC 1918 / RFC 5737. Requires scapy for inside.pcap.
"""
from __future__ import annotations

import json
import sys
from datetime import datetime, timedelta, timezone
from pathlib import Path

D0 = datetime(2026, 12, 7, 8, 0, 0, tzinfo=timezone.utc)
KIM, OTHER = "10.20.10.24", "10.20.10.31"
EDGE = "203.0.113.1"
EVIL, DROP = "203.0.113.95", "203.0.113.150"
ATTACKER = "198.51.100.44"


def t(minutes: float) -> datetime:
    return D0 + timedelta(minutes=minutes)


def write(out: Path, name: str, lines: list[str]) -> None:
    (out / name).write_text("\n".join(lines) + "\n", encoding="utf-8")


def main() -> None:
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)

    write(out, "email-gateway.log", [
        f"{t(2):%Y-%m-%dT%H:%M:%SZ} mid=9101 from=<ap@northwind-invoices.example> to=<kim@corp.example.com> "
        'subject="Invoice 88231 overdue" spf=softfail dkim=none dmarc=fail url_count=1 '
        'urls="http://northwind-invoices.example/inv/88231" url_category=newly-registered av=clean action=deliver '
        'reason="below quarantine threshold (score 4.9 < 5.0)"',
        f"{t(3):%Y-%m-%dT%H:%M:%SZ} mid=9102 from=<news@vendor.example.org> to=<all@corp.example.com> "
        'subject="Newsletter" spf=pass dkim=pass dmarc=pass url_count=2 av=clean action=deliver reason="clean"',
    ])

    def sq(m: float, client: str, code: str, size: int, method: str, url: str, user: str, peer: str, ctype: str, cat: str) -> str:
        return f"{t(m).timestamp():.3f} {120:6} {client} {code} {size} {method} {url} {user} {peer} {ctype} {cat}"

    write(out, "proxy-access.log", [
        sq(9.5, KIM, "TCP_MISS/200", 5120, "GET", "http://northwind-invoices.example/inv/88231", "kim",
           f"HIER_DIRECT/{EVIL}", "text/html", "newly-registered"),
        sq(9.6, KIM, "TCP_MISS/200", 48213, "GET", "http://northwind-invoices.example/inv/88231/Invoice_88231.zip", "kim",
           f"HIER_DIRECT/{EVIL}", "application/zip", "newly-registered"),
        sq(14.0, OTHER, "TCP_TUNNEL/200", 88000, "CONNECT", "docs.example.net:443", "lee", "HIER_DIRECT/192.0.2.10", "-", "business"),
        # note: no record for the upload at 41-44 min - the host went DIRECT (proxy bypass)
    ])

    write(out, "ngfw-events.csv", [
        "time_utc,src_ip,user,dst_ip,dst_port,application,risk,url_category,action,file_name,file_verdict,bytes_out,bytes_in",
        f"{t(9.6):%Y-%m-%dT%H:%M:%SZ},{KIM},CORP\\kim,{EVIL},80,web-browsing,medium,newly-registered,allow,Invoice_88231.zip,unknown,610,48213",
        f"{t(25):%Y-%m-%dT%H:%M:%SZ},{KIM},CORP\\kim,{DROP},443,ssl,high,unknown,allow,,,2100,5400",
        f"{t(41):%Y-%m-%dT%H:%M:%SZ},{KIM},CORP\\kim,{DROP},443,ssl,high,unknown,allow,,,61440000,90200",
    ])

    # Firewall/NAT syslog in LOCAL time UTC+3 (the device clock was never set to UTC)
    local = timezone(timedelta(hours=3))

    def fw(m: float, msg: str) -> str:
        return f"{t(m).astimezone(local):%b %d %H:%M:%S} FW1 {msg}"

    write(out, "fw-nat.log", [
        fw(9.5, f"%NAT-6-XLATE_CREATE: tcp {KIM}:51022 -> {EDGE}:20511 dst {EVIL}:80"),
        fw(9.7, f"%FW-6-SESS_END: tcp {KIM}:51022 {EVIL}:80 bytes_out=610 bytes_in=53333 reason=FIN"),
        fw(25.0, f"%NAT-6-XLATE_CREATE: tcp {KIM}:51090 -> {EDGE}:20733 dst {DROP}:443"),
        fw(30.0, f"%FW-4-DENY: tcp {ATTACKER}:40112 -> {EDGE}:3389 acl=ACL-OUTSIDE-IN"),
        fw(30.1, f"%FW-4-DENY: tcp {ATTACKER}:40113 -> {EDGE}:445 acl=ACL-OUTSIDE-IN"),
        "# --- syslog relay restarted: no messages received between 11:39 and 11:46 local ---",
        fw(47.0, f"%NAT-6-XLATE_CREATE: tcp {OTHER}:52200 -> {EDGE}:21001 dst 192.0.2.10:443"),
    ])

    rows = ["start_utc,end_utc,src,sport,dst,dport,proto,packets,bytes,sampling"]
    rows.append(f"{t(9.5):%Y-%m-%dT%H:%M:%SZ},{t(9.7):%Y-%m-%dT%H:%M:%SZ},{EDGE},20511,{EVIL},80,TCP,4,5333,1:10")
    rows.append(f"{t(25):%Y-%m-%dT%H:%M:%SZ},{t(25.2):%Y-%m-%dT%H:%M:%SZ},{EDGE},20733,{DROP},443,TCP,2,750,1:10")
    rows.append(f"{t(41):%Y-%m-%dT%H:%M:%SZ},{t(44):%Y-%m-%dT%H:%M:%SZ},{EDGE},20877,{DROP},443,TCP,4250,6144000,1:10")
    rows.append(f"{t(47):%Y-%m-%dT%H:%M:%SZ},{t(47.5):%Y-%m-%dT%H:%M:%SZ},{EDGE},21001,192.0.2.10,443,TCP,60,82000,1:10")
    write(out, "edge-flows.csv", rows)

    write(out, "lb-access.log", [
        f"{t(33):%d/%b/%Y:%H:%M:%S} lb1 haproxy: {EDGE}:39001 [fe_shop] be_shop/web2 200 "
        f'"GET /search?q=%27%20UNION%20SELECT%20username,password%20FROM%20users--%20- HTTP/1.1" xff={ATTACKER}',
        f"{t(33.2):%d/%b/%Y:%H:%M:%S} lb1 haproxy: {EDGE}:39002 [fe_shop] be_shop/web1 500 "
        f'"GET /search?q=%27%20AND%201=CONVERT(int,@@version)--%20- HTTP/1.1" xff={ATTACKER}',
    ])
    write(out, "web-access.log", [
        f'10.20.10.100 - - [{t(33):%d/%b/%Y:%H:%M:%S} +0000] "GET /search?q=%27%20UNION%20SELECT%20username,password%20FROM%20users--%20- HTTP/1.1" '
        '200 1840 "-" "Mozilla/5.0 (compatible; lab-scanner)"',
    ])

    alerts = [
        {"timestamp": f"{t(9.6):%Y-%m-%dT%H:%M:%S}.000000+0000", "event_type": "alert", "src_ip": EVIL, "src_port": 80,
         "dest_ip": KIM, "dest_port": 51022, "proto": "TCP",
         "alert": {"signature_id": 9000101, "signature": "LAB POLICY ZIP download from newly registered domain", "severity": 2}},
        {"timestamp": f"{t(33):%Y-%m-%dT%H:%M:%S}.000000+0000", "event_type": "alert", "src_ip": "10.20.10.100", "src_port": 39001,
         "dest_ip": "10.20.10.112", "dest_port": 8080, "proto": "TCP",
         "alert": {"signature_id": 9000202, "signature": "LAB WEB SQL injection UNION SELECT in URI", "severity": 1}},
    ]
    write(out, "eve-alerts.json", [json.dumps(a) for a in alerts])

    from scapy.all import IP, TCP, Ether, Raw, wrpcap
    req = b"GET /inv/88231/Invoice_88231.zip HTTP/1.1\r\nHost: northwind-invoices.example\r\nUser-Agent: Mozilla/5.0 LabBrowser\r\n\r\n"
    rsp = b"HTTP/1.1 200 OK\r\nContent-Type: application/zip\r\nContent-Length: 48000\r\n\r\nPK\x03\x04" + bytes(60)
    pk = [Ether() / IP(src=KIM, dst=EVIL) / TCP(sport=51022, dport=80, flags="S", seq=1),
          Ether() / IP(src=EVIL, dst=KIM) / TCP(sport=80, dport=51022, flags="SA", seq=100, ack=2),
          Ether() / IP(src=KIM, dst=EVIL) / TCP(sport=51022, dport=80, flags="A", seq=2, ack=101),
          Ether() / IP(src=KIM, dst=EVIL) / TCP(sport=51022, dport=80, flags="PA", seq=2, ack=101) / Raw(req),
          Ether() / IP(src=EVIL, dst=KIM) / TCP(sport=80, dport=51022, flags="PA", seq=101, ack=2 + len(req)) / Raw(rsp)]
    for i, p in enumerate(pk):
        p.time = t(9.6).timestamp() + i * 0.02
    wrpcap(str(out / "inside.pcap"), pk)
    print(f"case CORP-2026-1207 evidence written to {out}")


if __name__ == "__main__":
    main()
