#!/usr/bin/env bash
# Build one hypervisor of encor-lab-08-06 as a VXLAN VTEP.
# Usage: sudo UPLINK=eth1 ./host-setup.sh A|B
# Addresses are applied at runtime only; make them permanent with netplan if you keep the hosts.
set -euo pipefail

ROLE="${1:?usage: $0 A|B}"
UPLINK="${UPLINK:-eth1}"
case "$ROLE" in
  A) LOCAL=10.255.1.10; GW=10.255.1.1; REMOTE=10.255.2.10 ;;
  B) LOCAL=10.255.2.10; GW=10.255.2.1; REMOTE=10.255.1.10 ;;
  *) echo "role must be A or B" >&2; exit 1 ;;
esac

# Underlay: VXLAN adds 50 bytes (outer IPv4 20 + UDP 8 + VXLAN 8 + inner Ethernet 14).
ip link set "$UPLINK" mtu 1600 up
ip addr replace "$LOCAL/24" dev "$UPLINK"
ip route replace 10.255.0.0/16 via "$GW"

# Integration bridge and one VXLAN port per tenant: access tag (VLAN) <-> VNI (key).
ovs-vsctl --may-exist add-br br-int
ovs-vsctl --may-exist add-port br-int vxlan5010 tag=10 -- set interface vxlan5010 type=vxlan \
  options:remote_ip="$REMOTE" options:local_ip="$LOCAL" options:key=5010
ovs-vsctl --may-exist add-port br-int vxlan5020 tag=20 -- set interface vxlan5020 type=vxlan \
  options:remote_ip="$REMOTE" options:local_ip="$LOCAL" options:key=5020

HERE="$(cd "$(dirname "$0")" && pwd)"
if ! virsh net-info tenants >/dev/null 2>&1; then
  virsh net-define "$HERE/tenants.xml"
fi
virsh net-start tenants 2>/dev/null || true
virsh net-autostart tenants
ovs-vsctl show
