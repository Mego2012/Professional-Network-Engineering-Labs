#!/usr/bin/env bash
# Security+ lab 03-01: logical vs physical segmentation vs air gap, with Linux network namespaces.
# Usage: sudo bash segmentation_demo.sh up|test|down     (disposable VM; needs iproute2 with VLAN-aware bridges)
#   logical : it1 and ot1 share ONE bridge (br-shared) but are separated by VLAN 10 / VLAN 20
#   physical: it2 and ot2 hang off two different bridges with no link between them
#   air gap : hmi has no interface other than loopback
set -euo pipefail
[[ $EUID -eq 0 ]] || { echo "run as root" >&2; exit 1; }
NS="it1 ot1 it2 ot2 hmi"
up() {
  for n in $NS; do ip netns add "$n"; ip -n "$n" link set lo up; done
  ip link add br-shared type bridge vlan_filtering 1; ip link set br-shared up
  for pair in "it1 10 10.10.10.1" "ot1 20 10.10.10.2"; do
    # shellcheck disable=SC2086  # intentional word splitting of "name vid addr"
    set -- $pair
    ip link add "v-$1" type veth peer name eth0 netns "$1"
    ip link set "v-$1" master br-shared up
    bridge vlan del dev "v-$1" vid 1; bridge vlan add dev "v-$1" vid "$2" pvid untagged
    ip -n "$1" addr add "$3/24" dev eth0; ip -n "$1" link set eth0 up
  done
  ip link add br-it type bridge; ip link add br-ot type bridge; ip link set br-it up; ip link set br-ot up
  for pair in "it2 br-it 10.20.20.1" "ot2 br-ot 10.20.20.2"; do
    # shellcheck disable=SC2086  # intentional word splitting of "name vid addr"
    set -- $pair
    ip link add "v-$1" type veth peer name eth0 netns "$1"
    ip link set "v-$1" master "$2" up
    ip -n "$1" addr add "$3/24" dev eth0; ip -n "$1" link set eth0 up
  done
}
test_() {
  t() { if ip netns exec "$1" ping -c1 -W1 "$2" >/dev/null 2>&1; then r=reachable; else r=blocked; fi
        printf '%-34s %s\n' "$3" "$r"; }
  t it1 10.10.10.2 "logical  (same bridge, VLAN 10->20)"
  t it2 10.20.20.2 "physical (separate bridges)"
  echo "air gap  (hmi interfaces): $(ip -n hmi -br link | awk '{print $1}' | tr '\n' ' ')"
  bridge vlan del dev v-ot1 vid 20; bridge vlan add dev v-ot1 vid 10 pvid untagged
  t it1 10.10.10.2 "logical after ONE port VLAN change"
  bridge vlan del dev v-ot1 vid 10; bridge vlan add dev v-ot1 vid 20 pvid untagged
}
down() {
  for n in $NS; do ip netns del "$n" 2>/dev/null || true; done
  for b in br-shared br-it br-ot; do ip link del "$b" 2>/dev/null || true; done
}
case ${1:-} in up) up ;; test) test_ ;; down) down ;; *) echo "usage: $0 up|test|down"; exit 2 ;; esac
