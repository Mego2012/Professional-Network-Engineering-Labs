#!/usr/bin/env bash
# DESK1 - simulated "IP phone + PC" on one access port, for ccna-lab-06-06-edge-host-port-profiles.
# eth0 untagged  = the PC behind the phone (data VLAN 10)
# eth0.20 tagged = the phone itself (voice VLAN 20), exactly what a Cisco phone sends after CDP/LLDP-MED
# Run as root on any Linux with iproute2 (Ubuntu, Debian, Alpine + "apk add iproute2").
# Static review only - not executed on an emulator.
set -euo pipefail

NIC="${NIC:-eth0}"     # NIC cabled to ASW1 Gi0/1

ip link set "$NIC" up
ip address flush dev "$NIC"
ip address add 10.0.10.21/24 dev "$NIC"
ip route replace default via 10.0.10.1

ip link add link "$NIC" name "$NIC.20" type vlan id 20 2>/dev/null || true
ip link set "$NIC.20" up
ip address flush dev "$NIC.20"
ip address add 10.0.20.21/24 dev "$NIC.20"

ip -d link show "$NIC.20" | grep -o 'vlan protocol 802.1Q id [0-9]*'
ip -br address show
