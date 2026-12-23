#!/usr/bin/env bash
# Configure a static unicast VXLAN VTEP for encor-lab-08-10.
# Usage: sudo ./vtep.sh 1|2          (VTEP1 or VTEP2; underlay NIC eth1, host-facing NIC eth2)
set -euo pipefail
case "${1:?usage: $0 1|2}" in
  1) LOCAL=10.255.1.10; GW=10.255.1.1; REMOTE=10.255.2.10 ;;
  2) LOCAL=10.255.2.10; GW=10.255.2.1; REMOTE=10.255.1.10 ;;
  *) echo "argument must be 1 or 2" >&2; exit 1 ;;
esac
UNDERLAY="${UNDERLAY:-eth1}"
ACCESS="${ACCESS:-eth2}"

ip link set "$UNDERLAY" mtu 1600 up
ip addr replace "$LOCAL/24" dev "$UNDERLAY"
ip route replace 10.255.0.0/16 via "$GW"

# VNI 100, IANA port 4789, head-end (unicast) replication to one remote VTEP, MAC learning on.
ip link add vxlan100 type vxlan id 100 local "$LOCAL" remote "$REMOTE" dstport 4789 dev "$UNDERLAY"
ip link add br100 type bridge
ip link set vxlan100 master br100
ip link set "$ACCESS" master br100
ip link set vxlan100 up
ip link set "$ACCESS" up
ip link set br100 up
ip -d link show vxlan100
bridge fdb show dev vxlan100
