#!/usr/bin/env bash
# HV1 - virtualization host (initial state) for ccna-lab-01-08-architecture-ticket-set.
# Ticket-set starting state: may contain deliberate faults. Do not read before solving.
# VLAN-aware Linux bridge br0 (the host's virtual switch) trunked to LEAF1 Gi0/2; two "VMs"
# (network namespaces) on access ports of the vSwitch. Run as root. Static review only.
set -euo pipefail

TRUNK="${TRUNK:-eth1}"

ip link add br0 type bridge vlan_filtering 1
ip link set br0 up
ip link set "$TRUNK" master br0
ip link set "$TRUNK" up
bridge vlan del dev "$TRUNK" vid 1            # the uplink carries tagged VLANs only
bridge vlan add dev "$TRUNK" vid 110
bridge vlan add dev "$TRUNK" vid 120

# vm NAME ADDRESS GATEWAY VLAN - a workload on an untagged (access) port of the vSwitch
vm() {
    ip netns add "$1"
    ip netns exec "$1" ip link set lo up
    ip link add "v-$1" type veth peer name eth0 netns "$1"
    ip link set "v-$1" master br0
    ip link set "v-$1" up
    bridge vlan del dev "v-$1" vid 1
    bridge vlan add dev "v-$1" vid "$4" pvid untagged
    ip netns exec "$1" ip link set eth0 up
    ip netns exec "$1" ip address add "$2" dev eth0
    ip netns exec "$1" ip route add default via "$3"
}

vm vm1 10.30.110.11/24 10.30.110.1 110
vm vm2 10.30.120.11/24 10.30.120.1 110
bridge vlan show
