#!/usr/bin/env python3
"""Show one capture as the different data types a SOC works with.

  packets       full packet capture: one line per packet (what tcpdump shows)
  sessions      session data: one record per bidirectional 5-tuple (what NetFlow/IPFIX or Zeek conn.log keep)
  transactions  transaction data: application requests/responses (DNS query/answer, HTTP request, SMTP envelope)
  stats         statistical data: totals per protocol and top talkers
  metadata      metadata: facts extracted from packets without keeping payload (TLS SNI, HTTP User-Agent, MAIL FROM)

Usage: python3 pcap_views.py soc-sample.pcap sessions
Requires: pip install scapy
"""
from __future__ import annotations

import argparse
import re
from collections import Counter, defaultdict
from datetime import datetime, timezone

from scapy.all import DNS, ICMP, IP, TCP, UDP, Raw, rdpcap


def ts(t: float) -> str:
    return datetime.fromtimestamp(float(t), tz=timezone.utc).strftime("%H:%M:%S.%f")[:-3]


def proto_name(p) -> str:
    return "TCP" if TCP in p else "UDP" if UDP in p else "ICMP" if ICMP in p else str(p[IP].proto)


def ports(p) -> tuple[int, int]:
    if TCP in p:
        return p[TCP].sport, p[TCP].dport
    if UDP in p:
        return p[UDP].sport, p[UDP].dport
    return 0, 0


def view_packets(pkts) -> None:
    for p in pkts:
        s, d = ports(p)
        flags = f" [{p[TCP].flags}]" if TCP in p else ""
        size = len(p[Raw].load) if Raw in p else 0
        print(f"{ts(p.time)} {proto_name(p):4} {p[IP].src}.{s} > {p[IP].dst}.{d}{flags} len {size}")


def view_sessions(pkts) -> None:
    flows: dict[tuple, dict] = {}
    for p in pkts:
        s, d = ports(p)
        a, b = (p[IP].src, s), (p[IP].dst, d)
        key = (proto_name(p),) + (tuple(sorted([a, b])))
        f = flows.get(key)
        if f is None:
            f = flows[key] = {"start": p.time, "end": p.time, "init": a, "resp": b, "pkts": 0, "bytes": 0, "flags": set()}
        f["end"] = p.time
        f["pkts"] += 1
        f["bytes"] += len(p[IP])
        if TCP in p:
            f["flags"].update(str(p[TCP].flags))
    print(f"{'start':12} {'dur(s)':>7} {'proto':5} {'initiator':22} {'responder':22} {'pkts':>4} {'bytes':>6} flags")
    for key, f in sorted(flows.items(), key=lambda kv: kv[1]["start"]):
        dur = float(f["end"] - f["start"])
        flags = "".join(sorted(f["flags"])) or "-"
        print(f"{ts(f['start']):12} {dur:7.3f} {key[0]:5} {f['init'][0] + ':' + str(f['init'][1]):22} "
              f"{f['resp'][0] + ':' + str(f['resp'][1]):22} {f['pkts']:4} {f['bytes']:6} {flags}")


def view_transactions(pkts) -> None:
    for p in pkts:
        if DNS in p and p[DNS].qd is not None:
            name = p[DNS].qd.qname.decode().rstrip(".")
            if p[DNS].qr == 0:
                print(f"{ts(p.time)} DNS  query  {p[IP].src} -> {name}")
            else:
                answers = [str(p[DNS].an[i].rdata) for i in range(p[DNS].ancount)]
                print(f"{ts(p.time)} DNS  answer {name} = {', '.join(answers) or 'NXDOMAIN/none'}")
        elif TCP in p and Raw in p:
            load = p[Raw].load
            first = load.split(b"\r\n", 1)[0].decode(errors="replace")
            if re.match(r"^(GET|POST|PUT|HEAD|DELETE) ", first):
                host = re.search(rb"\r\nHost: ([^\r]+)", load)
                print(f"{ts(p.time)} HTTP request  {p[IP].src} {first} host={host.group(1).decode() if host else '?'}")
            elif first.startswith("HTTP/"):
                print(f"{ts(p.time)} HTTP response {first}")
            elif first.startswith(("MAIL FROM", "RCPT TO")) or first.startswith("250 2.0.0"):
                print(f"{ts(p.time)} SMTP {p[IP].src} {first}")


def view_stats(pkts) -> None:
    by_proto, bytes_by_src, ports_by_src = Counter(), Counter(), defaultdict(set)
    for p in pkts:
        by_proto[proto_name(p)] += 1
        bytes_by_src[p[IP].src] += len(p[IP])
        if TCP in p and p[TCP].flags == "S":
            ports_by_src[p[IP].src].add(p[TCP].dport)
    dur = float(pkts[-1].time - pkts[0].time)
    print(f"packets={len(pkts)} duration={dur:.2f}s avg_pps={len(pkts) / dur:.1f}")
    print("packets per protocol: " + ", ".join(f"{k}={v}" for k, v in by_proto.most_common()))
    print("top talkers (bytes sent):")
    for host, b in bytes_by_src.most_common(5):
        print(f"  {host:16} {b:6}")
    print("distinct destination ports in SYNs per source (scan indicator):")
    for host, ps in sorted(ports_by_src.items(), key=lambda kv: -len(kv[1])):
        print(f"  {host:16} {len(ps)}")


def sni(load: bytes) -> str | None:
    if len(load) < 6 or load[0] != 0x16 or load[5] != 0x01:
        return None
    i = 5 + 4 + 2 + 32
    i += 1 + load[i]
    i += 2 + int.from_bytes(load[i:i + 2], "big")
    i += 1 + load[i]
    end = i + 2 + int.from_bytes(load[i:i + 2], "big")
    i += 2
    while i + 4 <= end:
        etype, elen = int.from_bytes(load[i:i + 2], "big"), int.from_bytes(load[i + 2:i + 4], "big")
        if etype == 0:
            n = int.from_bytes(load[i + 7:i + 9], "big")
            return load[i + 9:i + 9 + n].decode()
        i += 4 + elen
    return None


def view_metadata(pkts) -> None:
    for p in pkts:
        if TCP in p and Raw in p:
            load = p[Raw].load
            name = sni(load)
            if name:
                print(f"{ts(p.time)} TLS  client={p[IP].src} server={p[IP].dst}:{p[TCP].dport} sni={name}")
            ua = re.search(rb"\r\nUser-Agent: ([^\r]+)", load)
            if ua:
                print(f"{ts(p.time)} HTTP client={p[IP].src} user_agent=\"{ua.group(1).decode()}\"")
            subj = re.search(rb"\r\nSubject: ([^\r]+)", load)
            if subj:
                print(f"{ts(p.time)} SMTP client={p[IP].src} subject=\"{subj.group(1).decode()}\"")


VIEWS = {"packets": view_packets, "sessions": view_sessions, "transactions": view_transactions,
         "stats": view_stats, "metadata": view_metadata}


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("pcap")
    ap.add_argument("view", choices=sorted(VIEWS))
    args = ap.parse_args()
    pkts = [p for p in rdpcap(args.pcap) if IP in p]
    VIEWS[args.view](pkts)


if __name__ == "__main__":
    main()
