#!/usr/bin/env bash
# Lab 03-06: test a host-firewall ruleset for real inside network namespaces (needs root, iproute2, nftables, netcat-openbsd).
#   ns lnx1  : the protected host  - 10.20.99.31/24 (admin side) and 10.20.10.31/24 (user side), ruleset loaded here
#   ns admin : 10.20.99.15         ns user : 10.20.10.55
# Listeners on lnx1: TCP 22 (ssh stand-in), 80, 3306. Probes: TCP 22/80/3306 from admin and user, and lnx1 -> admin TCP 4444.
# Usage: sudo bash fw_test.sh RULESET.nft
set -euo pipefail
RULES=$(readlink -f "$1")
cleanup() { for n in lnx1 admin user; do ip netns del "lab$n" 2>/dev/null || true; done; }
trap cleanup EXIT
cleanup
for n in lnx1 admin user; do ip netns add "lab$n"; ip -n "lab$n" link set lo up; done
ip link add va type veth peer name vb; ip link set va netns lablnx1; ip link set vb netns labadmin
ip link add vc type veth peer name vd; ip link set vc netns lablnx1; ip link set vd netns labuser
ip -n lablnx1 addr add 10.20.99.31/24 dev va; ip -n lablnx1 link set va up
ip -n labadmin addr add 10.20.99.15/24 dev vb; ip -n labadmin link set vb up
ip -n lablnx1 addr add 10.20.10.31/24 dev vc; ip -n lablnx1 link set vc up
ip -n labuser addr add 10.20.10.55/24 dev vd; ip -n labuser link set vd up
ip netns exec lablnx1 nft -f "$RULES"
for p in 22 80 3306; do ip netns exec lablnx1 nc -lk -p "$p" >/dev/null 2>&1 & done
ip netns exec labadmin nc -lk -p 4444 >/dev/null 2>&1 &
sleep 0.5
probe() { if ip netns exec "lab$1" nc -z -w 1 "$2" "$3" 2>/dev/null; then echo open; else echo blocked; fi; }
printf '%-26s %s\n' "test" "result"
for p in 22 80 3306; do
  printf '%-26s %s\n' "admin -> lnx1 tcp/$p" "$(probe admin 10.20.99.31 "$p")"
  printf '%-26s %s\n' "user  -> lnx1 tcp/$p" "$(probe user 10.20.10.31 "$p")"
done
printf '%-26s %s\n' "lnx1  -> admin tcp/4444" "$(probe lnx1 10.20.99.15 4444)"
echo "--- log lines (kernel ring buffer may be namespaced/unavailable in containers):"
dmesg 2>/dev/null | grep -E 'HOSTFW' | tail -3 || true
pkill -f 'nc -lk -p' || true
