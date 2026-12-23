#!/usr/bin/env bash
# Linux data plane for an EVPN leaf (encor-lab-08-11). Run on LEAF1 or LEAF2 before or after FRR starts;
# zebra discovers vxlan100 and its bridge, and bgpd advertises it because of "advertise-all-vni".
# Usage: sudo ./leaf-vxlan.sh 1|2
set -euo pipefail
case "${1:?usage: $0 1|2}" in
  1) LO=10.0.0.11 ;;
  2) LO=10.0.0.12 ;;
  *) echo "argument must be 1 or 2" >&2; exit 1 ;;
esac
ip link set eth1 mtu 1600 up
ip link add br100 type bridge
ip link set br100 addrgenmode none
# No "remote" and "nolearning": the flood list and remote MACs come from BGP EVPN, not from data-plane learning.
ip link add vxlan100 type vxlan id 100 local "$LO" dstport 4789 nolearning
ip link set vxlan100 master br100
ip link set eth2 master br100
bridge link set dev vxlan100 learning off neigh_suppress on
ip link set vxlan100 up
ip link set eth2 up
ip link set br100 up
