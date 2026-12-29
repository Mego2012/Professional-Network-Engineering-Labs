#!/usr/bin/env python3
"""Two header consistency checks that signature rules do not do well (Lab 04-07).

  names  Join DNS A answers to later TLS SNI / HTTP Host values: a name used towards an address that no DNS
         answer in the capture gave is suspicious (hard-coded IPs, domain fronting, /etc/hosts tampering).
  ttl    For every TCP flow, list packets from the same sender whose IPv4 TTL or IP-ID behaviour differs from
         that sender's first packet in the flow (forged RST/injection from a different hop distance or stack).

Usage: python3 header_checks.py names anomalies.pcap
       python3 header_checks.py ttl anomalies.pcap
"""
from __future__ import annotations

import argparse
import re
import struct
from collections import defaultdict
from datetime import datetime, timezone

from scapy.all import DNS, IP, TCP, DNSRR, rdpcap

HOST_RE = re.compile(rb"\r\nHost:\s*([^\r\n:]+)", re.I)


def sni_from(payload: bytes) -> str | None:
    """Return the server_name of a TLS ClientHello carried in one TCP segment, else None."""
    if len(payload) < 44 or payload[0] != 0x16 or payload[5] != 0x01:
        return None
    pos = 9 + 2 + 32                                    # record(5) + hs header(4) + version(2) + random(32)
    pos += 1 + payload[pos]                             # session id
    (clen,) = struct.unpack_from("!H", payload, pos)
    pos += 2 + clen                                     # cipher suites
    pos += 1 + payload[pos]                             # compression methods
    (elen,) = struct.unpack_from("!H", payload, pos)
    pos += 2
    end = pos + elen
    while pos + 4 <= end:
        etype, length = struct.unpack_from("!HH", payload, pos)
        if etype == 0:
            (nlen,) = struct.unpack_from("!H", payload, pos + 7)
            return payload[pos + 9:pos + 9 + nlen].decode(errors="replace")
        pos += 4 + length
    return None


def check_names(pkts) -> None:
    answers: dict[str, set[str]] = defaultdict(set)
    for p in pkts:
        if DNS in p and p[DNS].qr == 1:
            records = p[DNS].an if isinstance(p[DNS].an, list) else [p[DNS].an] if p[DNS].an else []
            for rr in records:                          # non-DNS data on UDP 53 simply yields no A records
                if isinstance(rr, DNSRR) and rr.type == 1:
                    answers[rr.rrname.decode().rstrip(".").lower()].add(rr.rdata)
            continue
        if IP in p and TCP in p and len(p[TCP].payload):
            data = bytes(p[TCP].payload)
            name, kind = sni_from(data), "TLS SNI"
            if name is None:
                m = HOST_RE.search(data)
                name, kind = (m.group(1).decode().lower(), "HTTP Host") if m else (None, "")
            if name is None:
                continue
            seen = answers.get(name.lower())
            if seen is None:
                verdict = "NO DNS ANSWER IN CAPTURE"
            elif p[IP].dst in seen:
                verdict = "ok (matches DNS)"
            else:
                verdict = "MISMATCH: DNS gave " + ",".join(sorted(seen))
            ts = datetime.fromtimestamp(float(p.time), tz=timezone.utc).strftime("%H:%M:%S")
            print(f"{ts} {p[IP].src} -> {p[IP].dst}:{p[TCP].dport:<5} {kind:<9} {name:<24} {verdict}")


def check_ttl(pkts) -> None:
    first: dict[tuple, tuple[int, int]] = {}
    for n, p in enumerate(pkts, start=1):
        if IP not in p or TCP not in p:
            continue
        ip, tcp = p[IP], p[TCP]
        key = (ip.src, tcp.sport, ip.dst, tcp.dport)
        if key not in first:
            first[key] = (ip.ttl, ip.id)
            continue
        ttl0, id0 = first[key]
        notes = []
        if ip.ttl != ttl0:
            notes.append(f"TTL {ttl0}->{ip.ttl}")
        if (id0 == 0) != (ip.id == 0):
            notes.append(f"IP-ID style {id0:#06x}->{ip.id:#06x}")
        if notes:
            print(f"frame {n:<4} {ip.src}:{tcp.sport} -> {ip.dst}:{tcp.dport} flags={tcp.flags!s:<3} " + "; ".join(notes))


def main() -> None:
    ap = argparse.ArgumentParser(description="Header consistency checks for Lab 04-07")
    ap.add_argument("check", choices=["names", "ttl"])
    ap.add_argument("pcap")
    args = ap.parse_args()
    pkts = rdpcap(args.pcap)
    (check_names if args.check == "names" else check_ttl)(pkts)


if __name__ == "__main__":
    main()
