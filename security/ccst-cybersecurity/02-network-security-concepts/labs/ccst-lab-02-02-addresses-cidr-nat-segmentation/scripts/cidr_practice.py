#!/usr/bin/env python3
"""CIDR practice and checking tool (standard library only).

    python3 cidr_practice.py check 10.10.20.0/27 192.168.1.77/22 2001:db8:10:20::/64
    python3 cidr_practice.py plan 10.10.0.0/22 USERS=200 SERVERS=25 MGMT=10 DMZ=5
    python3 cidr_practice.py quiz --count 5 --seed 7

`check` prints network, broadcast, usable range, host count, mask, wildcard and whether the range is private,
documentation, public or special. `plan` allocates subnets largest-first (VLSM). `quiz` asks questions and checks
your answers.
"""
from __future__ import annotations

import argparse
import ipaddress
import random
import sys

DOC_V4 = [ipaddress.ip_network(n) for n in ("192.0.2.0/24", "198.51.100.0/24", "203.0.113.0/24")]
CGNAT = ipaddress.ip_network("100.64.0.0/10")


def classify(net: ipaddress.IPv4Network | ipaddress.IPv6Network) -> str:
    if net.version == 4:
        if any(net.subnet_of(d) for d in DOC_V4):
            return "documentation (RFC 5737) - not routed"
        if net.subnet_of(CGNAT):
            return "shared/CGNAT (RFC 6598)"
    else:
        if net.subnet_of(ipaddress.ip_network("2001:db8::/32")):
            return "documentation (RFC 3849) - not routed"
        if net.subnet_of(ipaddress.ip_network("fc00::/7")):
            return "unique local (private, RFC 4193)"
    if net.is_loopback:
        return "loopback"
    if net.is_link_local:
        return "link-local"
    if net.is_multicast:
        return "multicast"
    if net.is_private:
        return "private (RFC 1918)" if net.version == 4 else "private/special"
    return "public (globally routable)"


def check(cidr: str) -> None:
    iface = ipaddress.ip_interface(cidr)
    net = iface.network
    print(f"{cidr}")
    print(f"  network      {net.network_address}/{net.prefixlen}   ({classify(net)})")
    if net.version == 4:
        hosts = max(net.num_addresses - 2, 0) if net.prefixlen < 31 else net.num_addresses
        first = net.network_address + (1 if net.prefixlen < 31 else 0)
        last = net.broadcast_address - (1 if net.prefixlen < 31 else 0)
        print(f"  mask         {net.netmask}   wildcard {net.hostmask}")
        print(f"  broadcast    {net.broadcast_address}")
        print(f"  usable       {first} - {last}   ({hosts} hosts)")
        if iface.ip not in (net.network_address, net.broadcast_address) or net.prefixlen >= 31:
            print(f"  given host   {iface.ip} is a valid host address")
        else:
            print(f"  given host   {iface.ip} is the network or broadcast address - not usable for a host")
    else:
        print(f"  addresses    2^{128 - net.prefixlen} = {net.num_addresses:,}")


def plan(base: str, needs: list[str]) -> None:
    pool = ipaddress.ip_network(base)
    wanted = sorted(((n.split("=")[0], int(n.split("=")[1])) for n in needs), key=lambda x: -x[1])
    free = [pool]
    print(f"VLSM plan inside {pool}")
    for name, hosts in wanted:
        prefix = 32 - (hosts + 2 - 1).bit_length()
        prefix = min(prefix, 30)
        for i, block in enumerate(free):
            if block.prefixlen <= prefix:
                sub = next(block.subnets(new_prefix=prefix))
                free.pop(i)
                free[i:i] = list(block.address_exclude(sub))
                free.sort(key=lambda b: (b.network_address, b.prefixlen))
                print(f"  {name:<10} needs {hosts:>4} -> {sub}  (usable {sub.num_addresses - 2})")
                break
        else:
            print(f"  {name:<10} needs {hosts:>4} -> DOES NOT FIT")
    print("  free: " + ", ".join(str(b) for b in free))


def quiz(count: int, seed: int | None) -> int:
    rnd = random.Random(seed)  # noqa: S311 - practice questions, not cryptography
    score = 0
    for i in range(1, count + 1):
        prefix = rnd.randint(20, 30)
        ip = ipaddress.IPv4Address(rnd.choice([0x0A000000, 0xAC100000, 0xC0A80000]) + rnd.randint(0, 0xFFFF))
        net = ipaddress.ip_network(f"{ip}/{prefix}", strict=False)
        ans = input(f"Q{i}. Host {ip}/{prefix}: network address? ").strip()
        ok = ans == str(net.network_address)
        ans2 = input("     usable hosts? ").strip()
        ok2 = ans2 == str(net.num_addresses - 2)
        score += ok + ok2
        print(f"     {'correct' if ok else 'wrong'} / {'correct' if ok2 else 'wrong'}: "
              f"{net.network_address}/{prefix}, {net.num_addresses - 2} hosts, broadcast {net.broadcast_address}")
    print(f"Score: {score}/{2 * count}")
    return 0


def main(argv: list[str]) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    sub = ap.add_subparsers(dest="cmd", required=True)
    c = sub.add_parser("check")
    c.add_argument("cidr", nargs="+")
    p = sub.add_parser("plan")
    p.add_argument("base")
    p.add_argument("needs", nargs="+", help="NAME=hosts")
    q = sub.add_parser("quiz")
    q.add_argument("--count", type=int, default=5)
    q.add_argument("--seed", type=int)
    a = ap.parse_args(argv)
    if a.cmd == "check":
        for x in a.cidr:
            check(x)
    elif a.cmd == "plan":
        plan(a.base, a.needs)
    else:
        return quiz(a.count, a.seed)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
