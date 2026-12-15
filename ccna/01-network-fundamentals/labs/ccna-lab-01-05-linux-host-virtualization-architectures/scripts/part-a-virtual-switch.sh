#!/usr/bin/env bash
# Part A - workloads on virtual switches, uplinked to R1 and separated by VRFs.
# ccna-lab-01-05-linux-host-virtualization-architectures. Run as root on HOST1.
# Static review only - not executed on an emulator.
set -euo pipefail
cd "$(dirname "$0")"
# shellcheck source=lib.sh
source ./lib.sh

UPLINK_A="${UPLINK_A:-eth1}"     # HOST1 NIC cabled to R1 Gi0/0 (TENANT-A)
UPLINK_B="${UPLINK_B:-eth2}"     # HOST1 NIC cabled to R1 Gi0/1 (TENANT-B)

# Two virtual switches in the host (like vSwitches in a hypervisor), one per tenant
for t in a b; do
    ip link add "br-$t" type bridge
    ip link set "br-$t" up
done
ip link set "$UPLINK_A" master br-a up
ip link set "$UPLINK_B" master br-b up

# workload NAME BRIDGE ADDRESS  - a namespace with eth0 plugged into a virtual switch
workload() {
    mkns "$1"
    ip link add "v-$1" type veth peer name eth0 netns "$1"
    ip link set "v-$1" master "$2" up
    ns "$1" ip link set eth0 up
    ns "$1" ip address add "$3" dev eth0
    ns "$1" ip route add default via 192.168.50.1
}

workload wl-a1 br-a 192.168.50.10/24
workload wl-a2 br-a 192.168.50.11/24
workload wl-b1 br-b 192.168.50.10/24     # same address as wl-a1: allowed, it is another tenant/VRF

echo "Part A ready: namespaces wl-a1, wl-a2 (br-a, TENANT-A) and wl-b1 (br-b, TENANT-B)"
