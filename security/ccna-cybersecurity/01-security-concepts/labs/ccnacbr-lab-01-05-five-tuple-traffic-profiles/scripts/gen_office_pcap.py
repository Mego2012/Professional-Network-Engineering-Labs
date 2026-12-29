#!/usr/bin/env python3
"""Generate a synthetic 30-minute office capture for lab ccnacbr-lab-01-05.

Everything is invented: RFC 1918 inside addresses, RFC 5737 outside addresses, example.com names.
No real traffic, no real payloads. The capture contains normal web/DNS/SMB use plus four planted
behaviours the learner must find: an exfiltration-like upload, a periodic cleartext beacon, a SYN
burst (port sweep) and a DNS-less connection.

Usage:  python3 gen_office_pcap.py --out office.pcap [--seed 7]
Needs:  pip install scapy
"""
from __future__ import annotations

import argparse
import random
from datetime import datetime, timezone

from scapy.all import DNS, DNSQR, DNSRR, IP, TCP, UDP, Ether, Raw, wrpcap

START = datetime(2026, 11, 2, 1, 50, 0, tzinfo=timezone.utc).timestamp()
GW_MAC = "52:54:00:00:00:01"
HOSTS = {  # ip: (mac, name)
    "10.0.10.11": ("52:54:00:0a:00:11", "HR-PC01"),
    "10.0.10.12": ("52:54:00:0a:00:12", "FIN-PC02"),
    "10.0.10.13": ("52:54:00:0a:00:13", "ENG-PC03"),
    "10.0.10.14": ("52:54:00:0a:00:14", "MKT-PC04"),
    "10.0.10.23": ("52:54:00:1a:2b:3c", "FIN-PC07"),
}
DNS_SRV = "10.0.100.53"
FILE_SRV = "10.0.100.20"
SAAS = ("portal.example.com", "203.0.113.80")
CDN = ("cdn.example.net", "203.0.113.120")
BEACON = ("updates.example.net", "203.0.113.99")
UNKNOWN = "198.51.100.77"
MSS = 1400


class Builder:
    def __init__(self, seed: int) -> None:
        self.rng = random.Random(seed)  # noqa: S311 - reproducible synthetic data, not cryptography
        self.pkts = []

    def _eth(self, src: str, dst: str):
        smac = HOSTS[src][0] if src in HOSTS else GW_MAC
        dmac = HOSTS[dst][0] if dst in HOSTS else GW_MAC
        return Ether(src=smac, dst=dmac)

    def add(self, t: float, pkt) -> None:
        pkt.time = START + t
        self.pkts.append(pkt)

    def dns(self, t: float, client: str, name: str, answer: str) -> None:
        qid = self.rng.randint(1, 65535)
        sport = self.rng.randint(49152, 65535)
        q = self._eth(client, DNS_SRV) / IP(src=client, dst=DNS_SRV) / UDP(sport=sport, dport=53) / DNS(
            id=qid, rd=1, qd=DNSQR(qname=name))
        r = self._eth(DNS_SRV, client) / IP(src=DNS_SRV, dst=client) / UDP(sport=53, dport=sport) / DNS(
            id=qid, qr=1, aa=0, rd=1, ra=1, qd=DNSQR(qname=name), an=DNSRR(rrname=name, ttl=300, rdata=answer))
        self.add(t, q)
        self.add(t + 0.004, r)

    def tcp_session(self, t: float, cli: str, srv: str, dport: int, up: int, down: int,
                    first_payload: bytes | None = None, sport: int | None = None) -> int:
        """Handshake, `up` bytes client->server, `down` bytes server->client, FIN. Returns source port."""
        sport = sport or self.rng.randint(49152, 65535)
        cseq, sseq = self.rng.randint(1, 2**31), self.rng.randint(1, 2**31)
        c2s = self._eth(cli, srv) / IP(src=cli, dst=srv)
        s2c = self._eth(srv, cli) / IP(src=srv, dst=cli)
        self.add(t, c2s / TCP(sport=sport, dport=dport, flags="S", seq=cseq))
        self.add(t + 0.02, s2c / TCP(sport=dport, dport=sport, flags="SA", seq=sseq, ack=cseq + 1))
        cseq += 1
        sseq += 1
        self.add(t + 0.021, c2s / TCP(sport=sport, dport=dport, flags="A", seq=cseq, ack=sseq))
        now = t + 0.03
        if first_payload:
            self.add(now, c2s / TCP(sport=sport, dport=dport, flags="PA", seq=cseq, ack=sseq) / Raw(first_payload))
            cseq += len(first_payload)
            up = max(up - len(first_payload), 0)
            now += 0.01
        for direction, total in (("up", up), ("down", down)):
            sent = 0
            while sent < total:
                size = min(MSS, total - sent)
                body = Raw(bytes(size))  # zero-filled: stands in for encrypted application data
                if direction == "up":
                    self.add(now, c2s / TCP(sport=sport, dport=dport, flags="A", seq=cseq, ack=sseq) / body)
                    cseq += size
                else:
                    self.add(now, s2c / TCP(sport=dport, dport=sport, flags="A", seq=sseq, ack=cseq) / body)
                    sseq += size
                sent += size
                now += 0.0012
            # one ACK for the whole burst keeps the file small
            if total:
                if direction == "up":
                    self.add(now, s2c / TCP(sport=dport, dport=sport, flags="A", seq=sseq, ack=cseq))
                else:
                    self.add(now, c2s / TCP(sport=sport, dport=dport, flags="A", seq=cseq, ack=sseq))
                now += 0.001
        self.add(now, c2s / TCP(sport=sport, dport=dport, flags="FA", seq=cseq, ack=sseq))
        self.add(now + 0.01, s2c / TCP(sport=dport, dport=sport, flags="FA", seq=sseq, ack=cseq + 1))
        self.add(now + 0.011, c2s / TCP(sport=sport, dport=dport, flags="A", seq=cseq + 1, ack=sseq + 1))
        return sport

    def syn_probe(self, t: float, cli: str, srv: str, dport: int, open_port: bool) -> None:
        sport = self.rng.randint(49152, 65535)
        seq = self.rng.randint(1, 2**31)
        self.add(t, self._eth(cli, srv) / IP(src=cli, dst=srv) / TCP(sport=sport, dport=dport, flags="S", seq=seq))
        flags = "SA" if open_port else "RA"
        self.add(t + 0.001, self._eth(srv, cli) / IP(src=srv, dst=cli) / TCP(
            sport=dport, dport=sport, flags=flags, seq=self.rng.randint(1, 2**31), ack=seq + 1))


def build(seed: int) -> list:
    b = Builder(seed)
    rng = b.rng
    # Normal behaviour: every host browses the SaaS portal and the CDN a few times.
    for ip in HOSTS:
        for _ in range(rng.randint(4, 6)):
            t = rng.uniform(0, 1700)
            name, addr = rng.choice([SAAS, CDN])
            b.dns(t, ip, name, addr)
            b.tcp_session(t + 0.01, ip, addr, 443, up=rng.randint(1500, 6000), down=rng.randint(150_000, 600_000))
    # Normal file-server use (small SMB reads).
    for ip in ("10.0.10.11", "10.0.10.12"):
        b.tcp_session(rng.uniform(100, 900), ip, FILE_SRV, 445, up=4000, down=rng.randint(200_000, 400_000))
    # Planted 1: FIN-PC07 stages data from the file server, then uploads to an address it never resolved.
    b.tcp_session(900.0, "10.0.10.23", FILE_SRV, 445, up=9000, down=3_200_000)
    b.tcp_session(1447.0, "10.0.10.23", UNKNOWN, 443, up=4_500_000, down=38_000, sport=51544)
    # Planted 2: ENG-PC03 cleartext beacon every 60 s (+/- 1 s jitter) to a lab "updates" host.
    b.dns(5.0, "10.0.10.13", BEACON[0], BEACON[1])
    for n in range(28):
        req = (b"GET /sync/check-in?id=ENG-PC03 HTTP/1.1\r\nHost: updates.example.net\r\n"
               b"User-Agent: SyncHelper/1.0\r\n\r\n")
        b.tcp_session(10.0 + n * 60 + rng.uniform(-1, 1), "10.0.10.13", BEACON[1], 80, up=len(req), down=180,
                      first_payload=req)
    # Planted 3: MKT-PC04 sweeps 40 ports on the server VLAN in about 8 seconds.
    for n, port in enumerate([21, 22, 23, 25, 53, 80, 110, 135, 139, 143, 389, 443, 445, 465, 587, 636, 993,
                              995, 1433, 1521, 2049, 3306, 3389, 5432, 5900, 5985, 6379, 8000, 8080, 8443,
                              9000, 9200, 10000, 11211, 27017, 50000, 161, 514, 873, 3128]):
        b.syn_probe(1200.0 + n * 0.2, "10.0.10.14", FILE_SRV, port, open_port=port in (445, 139, 135))
    b.pkts.sort(key=lambda p: p.time)
    return b.pkts


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--out", default="office.pcap")
    ap.add_argument("--seed", type=int, default=7)
    args = ap.parse_args()
    pkts = build(args.seed)
    wrpcap(args.out, pkts)
    print(f"wrote {len(pkts)} packets to {args.out}")


if __name__ == "__main__":
    main()
