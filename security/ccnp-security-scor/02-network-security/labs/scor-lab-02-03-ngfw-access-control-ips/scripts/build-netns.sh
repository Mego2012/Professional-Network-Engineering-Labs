#!/usr/bin/env bash
# Build a 4-namespace lab (inside, dmz, outside, fw) with veth links and load the nftables zone policy on fw.
# Needs root, iproute2, nftables, python3. Run on a disposable lab VM. Remove with: build-netns.sh down
set -euo pipefail
HERE="$(cd "$(dirname "$0")/.." && pwd)"
NS=(lab-in lab-dmz lab-out lab-fw)

down() {
  for n in "${NS[@]}"; do ip netns del "$n" 2>/dev/null || true; done
}

if [ "${1:-up}" = "down" ]; then down; echo "lab namespaces removed"; exit 0; fi
down
for n in "${NS[@]}"; do ip netns add "$n"; ip -n "$n" link set lo up; done

link() { # zone-ns host-if fw-if host-ip fw-ip gw
  ip link add "$2" netns "$1" type veth peer name "$3" netns lab-fw
  ip -n "$1" addr add "$4" dev "$2"; ip -n "$1" link set "$2" up
  ip -n lab-fw addr add "$5" dev "$3"; ip -n lab-fw link set "$3" up
  ip -n "$1" route add default via "$6"
}
link lab-in  eth0 veth-in  10.0.10.10/24      10.0.10.1/24      10.0.10.1
link lab-dmz eth0 veth-dmz 172.16.100.10/24   172.16.100.1/24   172.16.100.1
link lab-out eth0 veth-out 203.0.113.10/24    203.0.113.1/24    203.0.113.1
ip -n lab-out addr add 198.51.100.66/32 dev eth0      # a "known-bad" host on the simulated Internet
ip netns exec lab-fw sysctl -qw net.ipv4.ip_forward=1
ip netns exec lab-fw nft -f "$HERE/configs/nftables/fw-zones.nft"
echo "lab namespaces up; policy loaded"
