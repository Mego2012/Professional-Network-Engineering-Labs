#!/usr/bin/env python3
"""Reassemble one direction of a TCP conversation from a PCAP and carve the HTTP body or raw bytes.

This is what Wireshark does for you in "Follow TCP Stream" and "Export Objects"; doing it by hand
shows why sequence numbers matter (out-of-order, retransmitted and overlapping segments).

Examples:
    # list conversations
    python3 carve_tcp_payload.py baseline.pcap --list
    # server->client bytes of the conversation with client port 49812, strip HTTP headers
    python3 carve_tcp_payload.py baseline.pcap --client-port 49812 --direction s2c --http-body -o carved.zip
"""
from __future__ import annotations

import argparse
import hashlib
import sys

from scapy.all import IP, TCP, IPv6, rdpcap


def conversations(pkts):
    seen = {}
    for p in pkts:
        if TCP not in p:
            continue
        ip = p[IP] if IP in p else p[IPv6] if IPv6 in p else None
        if ip is None:
            continue
        if p[TCP].flags & 0x02 and not p[TCP].flags & 0x10:  # SYN without ACK = client
            seen[(ip.src, p[TCP].sport, ip.dst, p[TCP].dport)] = seen.get((ip.src, p[TCP].sport, ip.dst,
                                                                            p[TCP].dport), 0)
    return list(seen)


def reassemble(pkts, client_port: int, direction: str) -> bytes:
    """Order segments by sequence number; the first copy of each byte wins (like most stacks)."""
    segs = {}
    for p in pkts:
        if TCP not in p or not len(p[TCP].payload):
            continue
        t = p[TCP]
        if direction == "c2s" and t.sport == client_port or direction == "s2c" and t.dport == client_port:
            segs.setdefault(t.seq, bytes(t.payload))
    if not segs:
        return b""
    out = bytearray()
    base = min(segs)
    for seq in sorted(segs):
        data = segs[seq]
        start = seq - base
        if start > len(out):
            print(f"warning: gap of {start - len(out)} bytes before seq {seq} (missing segment)", file=sys.stderr)
            out.extend(b"\x00" * (start - len(out)))
        if start + len(data) > len(out):
            out.extend(data[len(out) - start:])
    return bytes(out)


def http_body(stream: bytes) -> bytes:
    head, sep, body = stream.partition(b"\r\n\r\n")
    if not sep:
        sys.exit("no HTTP header terminator found")
    for line in head.split(b"\r\n"):
        if line.lower().startswith(b"content-length:"):
            return body[: int(line.split(b":", 1)[1])]
    return body


def main() -> None:
    ap = argparse.ArgumentParser(description="Reassemble a TCP stream and carve its payload")
    ap.add_argument("pcap")
    ap.add_argument("--list", action="store_true", help="list TCP conversations (client side first)")
    ap.add_argument("--client-port", type=int)
    ap.add_argument("--direction", choices=["c2s", "s2c"], default="s2c")
    ap.add_argument("--http-body", action="store_true", help="strip the HTTP response/request headers")
    ap.add_argument("-o", "--output")
    args = ap.parse_args()
    pkts = rdpcap(args.pcap)
    if args.list:
        for c in conversations(pkts):
            print(f"{c[0]}:{c[1]} -> {c[2]}:{c[3]}")
        return
    if args.client_port is None:
        ap.error("--client-port is required unless --list is used")
    data = reassemble(pkts, args.client_port, args.direction)
    if args.http_body:
        data = http_body(data)
    if args.output:
        with open(args.output, "wb") as fh:
            fh.write(data)
    print(f"{len(data)} bytes  sha256={hashlib.sha256(data).hexdigest()}  magic={data[:4].hex()}")


if __name__ == "__main__":
    main()
