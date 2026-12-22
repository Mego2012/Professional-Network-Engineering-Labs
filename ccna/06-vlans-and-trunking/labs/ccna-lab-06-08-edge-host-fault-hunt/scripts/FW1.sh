#!/usr/bin/env bash
# FW1 - Linux stand-in for a routed firewall appliance, for ccna-lab-06-08-edge-host-fault-hunt.
# eth1 + eth2 form bond0 (IEEE 802.3ad / LACP), untagged in VLAN 100; inet0 holds a simulated Internet address.
# Run as root on Linux with iproute2 and the bonding module. Static review only - not executed on an emulator.
set -euo pipefail

M1="${M1:-eth1}"; M2="${M2:-eth2}"

modprobe bonding 2>/dev/null || true
ip link add bond0 type bond mode 802.3ad miimon 100 xmit_hash_policy layer3+4 2>/dev/null || true
for m in "$M1" "$M2"; do
    ip link set "$m" down
    ip link set "$m" master bond0
done
ip link set bond0 up
ip address replace 10.0.100.2/24 dev bond0

ip link add inet0 type dummy 2>/dev/null || true
ip link set inet0 up
ip address replace 198.51.100.1/32 dev inet0

ip route replace 10.0.0.0/16 via 10.0.100.1
sysctl -w net.ipv4.ip_forward=1 >/dev/null
grep -E 'Aggregator ID|Slave Interface|Partner Mac' /proc/net/bonding/bond0
