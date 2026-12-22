#!/usr/bin/env bash
# HV1 - simulated virtualization host for ccna-lab-06-06-edge-host-port-profiles.
# The physical NIC is an 802.1Q trunk; a Linux bridge plays the hypervisor's virtual switch (port group VLAN 110)
# and a network namespace plays a virtual machine with its own MAC address.
# Run as root on Linux with iproute2 (Ubuntu 22.04/24.04 cloud image recommended).
# Static review only - not executed on an emulator.
set -euo pipefail

NIC="${NIC:-eth0}"     # NIC cabled to ASW1 Gi0/2 (trunk: VLAN 110, 120; native 999 unused)

ip link set "$NIC" up

# 1. Hypervisor management interface: tagged VLAN 120 (like a VMkernel / host vNIC with a VLAN ID)
ip link add link "$NIC" name "$NIC.120" type vlan id 120 2>/dev/null || true
ip link set "$NIC.120" up
ip address flush dev "$NIC.120"
ip address add 10.0.120.10/24 dev "$NIC.120"
ip route replace default via 10.0.120.1

# 2. Virtual switch port group "VM-WEB" = bridge br110 uplinked to the VLAN 110 sub-interface.
#    STP stays off: the vSwitch must never send BPDUs to the physical switch (BPDU guard is on).
ip link add link "$NIC" name "$NIC.110" type vlan id 110 2>/dev/null || true
ip link add br110 type bridge stp_state 0 2>/dev/null || true
ip link set "$NIC.110" master br110
ip link set "$NIC.110" up
ip link set br110 up

# 3. Virtual machine VM1: a namespace connected to the port group by a veth pair (the "vNIC")
ip netns add vm1 2>/dev/null || true
ip link add veth-vm1 type veth peer name vm1-eth0 2>/dev/null || true
ip link set vm1-eth0 netns vm1
ip link set veth-vm1 master br110
ip link set veth-vm1 up
ip netns exec vm1 ip link set lo up
ip netns exec vm1 ip link set vm1-eth0 up
ip netns exec vm1 ip address add 10.0.110.11/24 dev vm1-eth0 2>/dev/null || true
ip netns exec vm1 ip route replace default via 10.0.110.1

bridge link show
ip netns exec vm1 ip -br link show vm1-eth0
