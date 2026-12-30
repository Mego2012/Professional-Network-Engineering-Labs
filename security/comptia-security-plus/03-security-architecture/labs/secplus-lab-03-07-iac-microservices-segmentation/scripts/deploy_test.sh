#!/usr/bin/env bash
# Security+ lab 03-07: deploy the rendered micro-segmentation policy on a namespace router and test flows.
# One namespace per service (first replica address), plus internet and monitoring.
# Usage: sudo bash deploy_test.sh <stack.yaml> up|test|down
set -euo pipefail
[[ $EUID -eq 0 ]] || { echo "run as root" >&2; exit 1; }
STACK=${1:?stack.yaml}; HERE=$(cd "$(dirname "$0")" && pwd)
# ns  address        gateway     listen ports
NODES=("gateway 10.0.50.11 10.0.50.1 443 9100" "catalog 10.0.60.11 10.0.60.1 8080 9100"
       "orders 10.0.60.21 10.0.60.1 8080 9100" "payments 10.0.70.11 10.0.70.1 8443 9100"
       "ordersdb 10.0.80.11 10.0.80.1 5432 9100" "internet 203.0.113.50 203.0.113.1" "monitoring 10.0.99.10 10.0.99.1")
up() {
  ip netns add r7; ip -n r7 link set lo up; ip netns exec r7 sysctl -qw net.ipv4.ip_forward=1
  for n in "${NODES[@]}"; do
    read -r name addr gw ports <<<"$n"
    ip netns add "$name"; ip -n "$name" link set lo up
    ip link add "r-$name" netns r7 type veth peer name eth0 netns "$name"
    ip -n r7 addr add "$gw/32" dev "r-$name" 2>/dev/null || true
    ip -n r7 link set "r-$name" up; ip -n r7 route add "$addr/32" dev "r-$name"
    ip -n "$name" addr add "$addr/32" dev eth0; ip -n "$name" link set eth0 up
    ip -n "$name" route add "$gw/32" dev eth0; ip -n "$name" route add default via "$gw"
    if [[ -n ${ports:-} ]]; then
      # shellcheck disable=SC2086  # ports is a space-separated list
      ip netns exec "$name" python3 "$HERE/listen.py" $ports >/dev/null 2>&1 &
    fi
  done
  python3 "$HERE/iac_tool.py" render "$STACK" | ip netns exec r7 nft -f -
  sleep 1
}
probe() { if ip netns exec "$1" timeout 2 bash -c "exec 3<>/dev/tcp/$2/$3" 2>/dev/null; then echo allowed; else echo blocked; fi; }
test_() {
  for t in "internet 10.0.50.11 443" "internet 10.0.60.21 8080" "gateway 10.0.60.21 8080" "gateway 10.0.80.11 5432" \
           "orders 10.0.80.11 5432" "orders 10.0.70.11 8443" "catalog 10.0.70.11 8443" "monitoring 10.0.80.11 9100" \
           "monitoring 10.0.80.11 5432"; do
    read -r s d p <<<"$t"; printf '%-11s -> %-17s %s\n' "$s" "$d:$p" "$(probe "$s" "$d" "$p")"
  done
}
down() {
  pkill -f "$HERE/listen.py" 2>/dev/null || true
  for n in r7 gateway catalog orders payments ordersdb internet monitoring; do ip netns del "$n" 2>/dev/null || true; done
}
case ${2:-} in up) up ;; test) test_ ;; down) down ;; *) echo "usage: $0 <stack.yaml> up|test|down"; exit 2 ;; esac
