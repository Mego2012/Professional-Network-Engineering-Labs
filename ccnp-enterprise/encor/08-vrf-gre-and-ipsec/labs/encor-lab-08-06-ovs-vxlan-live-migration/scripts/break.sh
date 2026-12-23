#!/usr/bin/env bash
# Instructor fault injection for encor-lab-08-06 (Task 7). Run on each host after Task 6 works,
# and load configs/initial/R1.cfg on R1 (fault 2, underlay MTU).
# Usage: sudo ./break.sh A|B
set -euo pipefail
case "${1:?usage: $0 A|B}" in
  A)  # Fault 4: tenant B VM placed in tenant A's VLAN on the virtual switch
      VNET="$(virsh domiflist vm3 | awk '$3 == "tenants" {print $1}')"
      ovs-vsctl set port "$VNET" tag=10 ;;
  B)  # Fault 1: VNI mismatch for tenant A; Fault 3: libvirt network missing on the migration target
      ovs-vsctl set interface vxlan5010 options:key=5011
      virsh net-autostart tenants --disable
      virsh net-destroy tenants ;;
  *)  echo "role must be A or B" >&2; exit 1 ;;
esac
echo "faults injected on host $1"
