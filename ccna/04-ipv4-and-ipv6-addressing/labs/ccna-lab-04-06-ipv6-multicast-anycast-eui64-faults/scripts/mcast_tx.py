#!/usr/bin/env python3
"""Send numbered UDP datagrams to an IPv6 multicast group out of one interface.

Example: python3 mcast_tx.py ff05::db8:10 --iface eth0 --port 5010 --count 10 --hops 1
"""
from __future__ import annotations

import argparse
import socket
import time


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("group", help="IPv6 multicast group, e.g. ff05::db8:10")
    parser.add_argument("--iface", default="eth0", help="outgoing interface (default eth0)")
    parser.add_argument("--port", type=int, default=5010, help="UDP port (default 5010)")
    parser.add_argument("--count", type=int, default=10, help="number of datagrams (default 10)")
    parser.add_argument("--hops", type=int, default=1, help="multicast hop limit (default 1)")
    args = parser.parse_args()

    ifindex = socket.if_nametoindex(args.iface)
    sock = socket.socket(socket.AF_INET6, socket.SOCK_DGRAM)
    sock.setsockopt(socket.IPPROTO_IPV6, socket.IPV6_MULTICAST_IF, ifindex)
    sock.setsockopt(socket.IPPROTO_IPV6, socket.IPV6_MULTICAST_HOPS, args.hops)
    for seq in range(1, args.count + 1):
        sock.sendto(f"sample {seq} to {args.group}".encode(), (args.group, args.port, 0, ifindex))
        print(f"sent sample {seq} to {args.group} via {args.iface}", flush=True)
        time.sleep(1)


if __name__ == "__main__":
    main()
