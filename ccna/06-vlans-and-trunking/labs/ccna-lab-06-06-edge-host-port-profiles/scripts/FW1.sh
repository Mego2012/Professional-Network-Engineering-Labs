#!/usr/bin/env bash
# FW1 - stand-in for a routed firewall appliance (inside interface only) for ccna-lab-06-06-edge-host-port-profiles.
# A real NGFW (FTD, ASA, FortiGate, ...) needs its own licence; this Linux node only reproduces how the appliance
# attaches to the switch: one untagged inside interface in a transit VLAN, routing, and an "Internet" test address.
# Run as root on Linux with iproute2. Static review only - not executed on an emulator.
set -euo pipefail

INSIDE="${INSIDE:-eth0}"   # NIC cabled to ASW1 Gi0/3 (access VLAN 100)

ip link set "$INSIDE" up
ip address flush dev "$INSIDE"
ip address add 10.0.100.2/24 dev "$INSIDE"

# Simulated Internet address behind the appliance (RFC 5737 documentation range)
ip link add inet0 type dummy 2>/dev/null || true
ip link set inet0 up
ip address add 198.51.100.1/32 dev inet0 2>/dev/null || true

# Return route to the campus through DSW1, and forwarding as a router-mode appliance would do
ip route replace 10.0.0.0/16 via 10.0.100.1
sysctl -w net.ipv4.ip_forward=1 >/dev/null
ip -br address show
