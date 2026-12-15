#!/usr/bin/env bash
# Part D - hub-and-spoke WAN, an on-premises server, the Internet and a cloud VPC, with WAN delay.
# The sandbox routes private prefixes across "inet" in the clear to keep the focus on topology and
# latency; in production that path is an IPsec VPN (or a private interconnect) plus NAT for Internet use.
# Run as root on HOST1. Static review only.
set -euo pipefail
cd "$(dirname "$0")"
# shellcheck source=lib.sh
source ./lib.sh

for r in hq br1 br2 inet cloud; do mkns "$r" router; done
mkns hq-srv

p2p hq to-br1 10.255.101.1/30 br1 to-hq 10.255.101.2/30     # private WAN circuit (spoke 1)
p2p hq to-br2 10.255.102.1/30 br2 to-hq 10.255.102.2/30     # private WAN circuit (spoke 2)
p2p hq to-inet 203.0.113.2/30 inet to-hq 203.0.113.1/30     # HQ Internet access
p2p br1 to-inet 203.0.113.6/30 inet to-br1 203.0.113.5/30   # branch 1 broadband (unused at first)
p2p inet to-cloud 203.0.113.9/30 cloud to-inet 203.0.113.10/30
p2p hq to-srv 10.0.100.1/24 hq-srv eth0 10.0.100.10/24      # on-premises data center server

# Site LANs and the cloud workload (dummy interfaces = always-up LAN addresses)
ns br1 ip link add lan0 type dummy && ns br1 ip link set lan0 up && ns br1 ip address add 10.1.0.1/24 dev lan0
ns br2 ip link add lan0 type dummy && ns br2 ip link set lan0 up && ns br2 ip address add 10.2.0.1/24 dev lan0
ns cloud ip link add vpc0 type dummy && ns cloud ip link set vpc0 up && ns cloud ip address add 172.16.10.10/24 dev vpc0

# One-way delays: WAN circuits 10 ms per direction, Internet links 5 ms per direction
for pair in "hq to-br1" "br1 to-hq" "hq to-br2" "br2 to-hq"; do
    # shellcheck disable=SC2086
    wan_delay $pair 10ms
done
for pair in "hq to-inet" "inet to-hq" "br1 to-inet" "inet to-br1" "inet to-cloud" "cloud to-inet"; do
    # shellcheck disable=SC2086
    wan_delay $pair 5ms
done

# Routing: hub-and-spoke, all branch traffic (Internet and cloud too) backhauled through HQ
ns hq-srv ip route add default via 10.0.100.1
ns hq ip route add 10.1.0.0/24 via 10.255.101.2
ns hq ip route add 10.2.0.0/24 via 10.255.102.2
ns hq ip route add default via 203.0.113.1
ns br1 ip route add default via 10.255.101.1
ns br2 ip route add default via 10.255.102.1
ns inet ip route add 172.16.10.0/24 via 203.0.113.10
ns inet ip route add 10.0.0.0/8 via 203.0.113.2
ns cloud ip route add default via 203.0.113.9

echo "Part D ready: on-prem server 10.0.100.10, branch LANs 10.1.0.1 / 10.2.0.1, cloud VM 172.16.10.10"
