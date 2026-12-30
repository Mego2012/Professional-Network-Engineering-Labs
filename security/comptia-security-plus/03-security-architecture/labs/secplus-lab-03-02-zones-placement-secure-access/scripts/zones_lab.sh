#!/usr/bin/env bash
# Security+ lab 03-02: security zones, device placement, attack surface and failure modes with network namespaces.
# Usage: sudo bash zones_lab.sh up | test | failopen | failclosed | down
# Namespaces: fw (router/firewall), inet (Internet host), web (DMZ), db (server zone), user (inside), mgmt.
set -euo pipefail
[[ $EUID -eq 0 ]] || { echo "run as root" >&2; exit 1; }
LAB=$(cd "$(dirname "$0")/.." && pwd)
# name  fw-side-if  host-addr        fw-addr
HOSTS=("inet o-out 203.0.113.50/24 203.0.113.1/24"
       "web  o-dmz 10.0.50.10/24  10.0.50.1/24"
       "db   o-srv 10.0.100.20/24 10.0.100.1/24"
       "user o-usr 10.0.10.50/24  10.0.10.1/24"
       "mgmt o-mgt 10.0.99.10/24  10.0.99.1/24")

up() {
  ip netns add fw; ip -n fw link set lo up
  ip netns exec fw sysctl -qw net.ipv4.ip_forward=1
  for h in "${HOSTS[@]}"; do
    read -r n fif haddr faddr <<<"$h"
    ip netns add "$n"; ip -n "$n" link set lo up
    ip link add "$fif" netns fw type veth peer name eth0 netns "$n"
    ip -n fw addr add "$faddr" dev "$fif"; ip -n fw link set "$fif" up
    ip -n "$n" addr add "$haddr" dev eth0; ip -n "$n" link set eth0 up
    ip -n "$n" route add default via "${faddr%/*}"
  done
  # services: web 80/443 + an admin panel on 8080 (attack surface!), db 5432 + ssh-like 22 on every host
  ip netns exec web python3 "$LAB/scripts/listen.py" 80 443 8080 22 &
  ip netns exec db python3 "$LAB/scripts/listen.py" 5432 22 &
  ip netns exec fw python3 "$LAB/scripts/listen.py" 22 &
  ip netns exec fw nft -f "$LAB/configs/fw-zones.nft"
}

probe() { # ns ip port
  if ip netns exec "$1" nc -z -w1 "$2" "$3" 2>/dev/null; then echo open; else echo closed; fi
}

test_() {
  printf '%-6s -> %-22s %s\n' FROM "TO:PORT" RESULT
  for t in "inet 10.0.50.10 443" "inet 10.0.50.10 8080" "inet 10.0.100.20 5432" "web 10.0.100.20 5432" \
           "web 10.0.100.20 22" "user 10.0.50.10 443" "user 10.0.100.20 5432" "mgmt 10.0.100.20 22" \
           "inet 203.0.113.1 22" "mgmt 10.0.99.1 22"; do
    read -r s d p <<<"$t"
    printf '%-6s -> %-22s %s\n' "$s" "$d:$p" "$(probe "$s" "$d" "$p")"
  done
}

failopen()   { ip netns exec fw nft flush ruleset; echo "firewall rules gone, kernel forwards everything (fail open)"; test_; }
failclosed() { ip netns exec fw nft flush ruleset; ip netns exec fw sysctl -qw net.ipv4.ip_forward=0
               echo "firewall rules gone, forwarding disabled (fail closed)"; test_; }

down() {
  pkill -f "$LAB/scripts/listen.py" 2>/dev/null || true
  for h in fw inet web db user mgmt; do ip netns del "$h" 2>/dev/null || true; done
}
case ${1:-} in up) up ;; test) test_ ;; failopen) failopen ;; failclosed) failclosed ;; down) down ;;
  *) echo "usage: $0 up|test|failopen|failclosed|down"; exit 2 ;; esac
