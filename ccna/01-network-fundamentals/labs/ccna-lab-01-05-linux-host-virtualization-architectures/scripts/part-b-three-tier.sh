#!/usr/bin/env bash
# Part B - a miniature three-tier campus: access (bridges) -> distribution (routers) -> core (router).
# Run as root on HOST1. Static review only.
set -euo pipefail
cd "$(dirname "$0")"
# shellcheck source=lib.sh
source ./lib.sh

mkns core1 router
mkns dist1 router
mkns dist2 router
mkns acc1
mkns acc2
mkns tt-h1
mkns tt-h2

# Core <-> distribution: routed point-to-point links
p2p core1 to-dist1 10.255.1.1/30 dist1 to-core 10.255.1.2/30
p2p core1 to-dist2 10.255.2.1/30 dist2 to-core 10.255.2.2/30
# Distribution <-> access: the distribution router holds the users' gateway (like an SVI)
p2p dist1 to-acc1 10.1.10.1/24 acc1 uplink -
p2p dist2 to-acc2 10.2.20.1/24 acc2 uplink -
# Access <-> hosts
p2p acc1 p1 - tt-h1 eth0 10.1.10.10/24
p2p acc2 p1 - tt-h2 eth0 10.2.20.10/24
mkbridge acc1 uplink p1
mkbridge acc2 uplink p1

ns tt-h1 ip route add default via 10.1.10.1
ns tt-h2 ip route add default via 10.2.20.1
ns dist1 ip route add default via 10.255.1.1
ns dist2 ip route add default via 10.255.2.1
ns core1 ip route add 10.1.0.0/16 via 10.255.1.2
ns core1 ip route add 10.2.0.0/16 via 10.255.2.2

echo "Part B ready: tt-h1 10.1.10.10 (block 1) and tt-h2 10.2.20.10 (block 2)"
