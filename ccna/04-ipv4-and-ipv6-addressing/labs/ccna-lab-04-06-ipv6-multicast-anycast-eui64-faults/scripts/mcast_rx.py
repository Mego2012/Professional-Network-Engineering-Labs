#!/usr/bin/env python3
"""Join an IPv6 multicast group on one interface and print every datagram received.

Example: python3 mcast_rx.py ff05::db8:10 --iface eth0 --port 5010
The kernel sends the MLD report for the group as soon as the socket joins it.
"""
from __future__ import annotations

import argparse
import socket
import struct


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("group", help="IPv6 multicast group, e.g. ff05::db8:10")
    parser.add_argument("--iface", default="eth0", help="interface to join the group on (default eth0)")
    parser.add_argument("--port", type=int, default=5010, help="UDP port (default 5010)")
    args = parser.parse_args()

    ifindex = socket.if_nametoindex(args.iface)
    sock = socket.socket(socket.AF_INET6, socket.SOCK_DGRAM)
    sock.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    sock.bind(("::", args.port))
    mreq = socket.inet_pton(socket.AF_INET6, args.group) + struct.pack("@I", ifindex)
    sock.setsockopt(socket.IPPROTO_IPV6, socket.IPV6_JOIN_GROUP, mreq)
    print(f"joined {args.group} on {args.iface} (ifindex {ifindex}), listening on UDP {args.port}", flush=True)
    while True:
        data, src = sock.recvfrom(2048)
        print(f"from {src[0]}: {data.decode(errors='replace')}", flush=True)


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        pass
