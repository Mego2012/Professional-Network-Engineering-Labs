#!/usr/bin/env bash
# Part C - a 2-spine / 3-leaf fabric with equal-cost multipath (ECMP) from every leaf.
# Run as root on HOST1. Static review only.
set -euo pipefail
cd "$(dirname "$0")"
# shellcheck source=lib.sh
source ./lib.sh

for s in 1 2; do mkns "spine$s" router; done
for l in 1 2 3; do
    mkns "leaf$l" router
    # Hash on source/destination IP *and* ports (L4) so different flows can take different spines
    ns "leaf$l" sysctl -qw net.ipv4.fib_multipath_hash_policy=1
    # Stop using a next hop whose link has lost carrier
    ns "leaf$l" sysctl -qw net.ipv4.conf.all.ignore_routes_with_linkdown=1
    ns "leaf$l" sysctl -qw net.ipv4.conf.default.ignore_routes_with_linkdown=1
    mkns "sl-h$l"
done

# Every leaf connects to every spine; leaves never connect to leaves, spines never to spines
for s in 1 2; do
    for l in 1 2 3; do
        p2p "spine$s" "to-leaf$l" "10.255.$s$l.1/30" "leaf$l" "to-spine$s" "10.255.$s$l.2/30"
    done
done

for l in 1 2 3; do
    p2p "leaf$l" to-host "10.100.$l.1/24" "sl-h$l" eth0 "10.100.$l.10/24"
    ns "sl-h$l" ip route add default via "10.100.$l.1"
    # One route, two equal next hops (one per spine)
    ns "leaf$l" ip route add 10.100.0.0/16 \
        nexthop via "10.255.1$l.1" nexthop via "10.255.2$l.1"
    for s in 1 2; do
        ns "spine$s" ip route add "10.100.$l.0/24" via "10.255.$s$l.2"
    done
done

echo "Part C ready: sl-h1 10.100.1.10, sl-h2 10.100.2.10, sl-h3 10.100.3.10"
