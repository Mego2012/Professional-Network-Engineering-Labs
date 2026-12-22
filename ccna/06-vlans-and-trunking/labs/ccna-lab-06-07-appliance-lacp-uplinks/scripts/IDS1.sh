#!/usr/bin/env bash
# IDS1 - passive sensor on a SPAN destination port, for ccna-lab-06-07-appliance-lacp-uplinks.
# The sensor NIC has no IP address: it only receives copies of DMZ1's traffic.
# Run as root on Linux with tcpdump. Static review only - not executed on an emulator.
set -euo pipefail
NIC="${NIC:-eth0}"     # NIC cabled to DSW1 Gi1/1 (SPAN destination)
ip address flush dev "$NIC"
ip link set "$NIC" up promisc on
echo "Capturing copies of DMZ1 traffic on $NIC (Ctrl+C to stop)"
tcpdump -ni "$NIC" -e -c 20 'host 10.0.200.10'
