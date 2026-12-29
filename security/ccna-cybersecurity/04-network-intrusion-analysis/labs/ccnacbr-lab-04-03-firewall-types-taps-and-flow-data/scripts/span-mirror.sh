#!/usr/bin/env bash
# FW1 - software SPAN with tc: copy traffic of a source interface to the sensor port.
# Usage: sudo ./span-mirror.sh add  eth1 eth4 both     # both | ingress | egress
#        sudo ./span-mirror.sh del  eth1
set -euo pipefail
action=${1:?add|del}
src=${2:?source interface}
dst=${3:-eth4}
dir=${4:-both}

if [[ $action == del ]]; then
  tc qdisc del dev "$src" ingress 2>/dev/null || true
  tc qdisc del dev "$src" root 2>/dev/null || true
  echo "mirror on $src removed"
  exit 0
fi

ip link set "$dst" up
if [[ $dir == both || $dir == ingress ]]; then
  tc qdisc add dev "$src" handle ffff: ingress
  tc filter add dev "$src" parent ffff: matchall action mirred egress mirror dev "$dst"
fi
if [[ $dir == both || $dir == egress ]]; then
  tc qdisc add dev "$src" handle 1: root prio
  tc filter add dev "$src" parent 1: matchall action mirred egress mirror dev "$dst"
fi
echo "mirroring $src ($dir) -> $dst"
tc filter show dev "$src" ingress 2>/dev/null || true
