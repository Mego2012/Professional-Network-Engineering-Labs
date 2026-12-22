#!/usr/bin/env bash
# HV1 - simulated virtualization host for ccna-lab-06-08-edge-host-fault-hunt.
# Uplink eth0 = 802.1Q trunk. Host management on VLAN 120; port groups br110 (VM1) and br130 (VM2).
# Run as root on Linux with iproute2 (Ubuntu 22.04/24.04 cloud image recommended).
# Static review only - not executed on an emulator.
set -euo pipefail

NIC="${NIC:-eth0}"     # NIC cabled to ASW1 Gi0/2

ip link set "$NIC" up

# Host management interface (tagged VLAN 120)
ip link add link "$NIC" name "$NIC.120" type vlan id 120 2>/dev/null || true
ip link set "$NIC.120" up
ip address replace 10.0.120.10/24 dev "$NIC.120"
ip route replace default via 10.0.120.1

# One port group (bridge) and one VM (namespace) per VLAN. STP off: a vSwitch never sends BPDUs.
add_vm() {   # add_vm <vlan> <vm-name> <vm-ip/len> <gateway>
    local vlan="$1" vm="$2" addr="$3" gw="$4"
    ip link add link "$NIC" name "$NIC.$vlan" type vlan id "$vlan" 2>/dev/null || true
    ip link add "br$vlan" type bridge stp_state 0 2>/dev/null || true
    ip link set "$NIC.$vlan" master "br$vlan"
    ip link set "$NIC.$vlan" up
    ip link set "br$vlan" up
    ip netns add "$vm" 2>/dev/null || true
    ip link add "veth-$vm" type veth peer name "$vm-eth0" 2>/dev/null || true
    ip link set "$vm-eth0" netns "$vm" 2>/dev/null || true
    ip link set "veth-$vm" master "br$vlan"
    ip link set "veth-$vm" up
    ip netns exec "$vm" ip link set lo up
    ip netns exec "$vm" ip link set "$vm-eth0" up
    ip netns exec "$vm" ip address replace "$addr" dev "$vm-eth0"
    ip netns exec "$vm" ip route replace default via "$gw"
}

add_vm 110 vm1 10.0.110.11/24 10.0.110.1
add_vm 130 vm2 10.0.130.11/24 10.0.130.1

bridge link show
for b in br110 br130; do echo "$b stp_state=$(cat /sys/class/net/$b/bridge/stp_state)"; done
