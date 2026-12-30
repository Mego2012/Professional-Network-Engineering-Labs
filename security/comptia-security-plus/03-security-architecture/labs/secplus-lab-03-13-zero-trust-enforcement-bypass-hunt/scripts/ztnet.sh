#!/usr/bin/env bash
# Security+ lab 03-13: Zero Trust enforcement test bed in network namespaces (lab-owned systems only).
# Usage: sudo ZT_KEY=... bash ztnet.sh up <config-dir> | attack | down
#   <config-dir> contains pep.yaml, app.yaml, fw.nft
set -euo pipefail
[[ $EUID -eq 0 ]] || { echo "run as root" >&2; exit 1; }
HERE=$(cd "$(dirname "$0")" && pwd); LAB=$(dirname "$HERE"); RUN=/run/zt13
NODES=("client 10.0.10.50 10.0.10.1" "pep 10.0.50.10 10.0.50.1" "app 10.0.100.20 10.0.100.1")
up() {
  local cfg; cfg=$(cd "${1:?config dir}" && pwd); mkdir -p "$RUN"; cp "$LAB/data/posture.json" "$RUN/posture.json"
  ip netns add zr; ip -n zr link set lo up; ip netns exec zr sysctl -qw net.ipv4.ip_forward=1
  for n in "${NODES[@]}"; do
    read -r name addr gw <<<"$n"
    ip netns add "$name"; ip -n "$name" link set lo up
    ip link add "z-$name" netns zr type veth peer name eth0 netns "$name"
    ip -n zr addr add "$gw/24" dev "z-$name"; ip -n zr link set "z-$name" up
    ip -n "$name" addr add "$addr/24" dev eth0; ip -n "$name" link set eth0 up
    ip -n "$name" route add default via "$gw"
  done
  ip netns exec zr nft -f "$cfg/fw.nft"
  ip netns exec app python3 "$HERE/ztlab.py" app "$cfg/app.yaml" >"$RUN/app.log" 2>&1 &
  ip netns exec pep python3 "$HERE/ztlab.py" pep "$cfg/pep.yaml" "$RUN/posture.json" http://10.0.100.20:8080 >"$RUN/pep.log" 2>&1 &
  for _ in $(seq 1 50); do   # wait until app and PEP listen
    grep -q ':8080 ' <<<"$(ip netns exec app ss -ltn)" && grep -q ':8443 ' <<<"$(ip netns exec pep ss -ltn)" && break
    sleep 0.2
  done
}
get() { # label url [headers...]
  local label=$1 url=$2; shift 2
  local args=(-s -m 3); for h in "$@"; do args+=(-H "$h"); done
  local out; out=$(ip netns exec client curl "${args[@]}" -w ' [%{http_code}]' "$url" 2>/dev/null | tr -d '\n' || true)
  [[ $out == " [000]" ]] && out="[no connection - blocked or not listening]"
  printf '%-52s %s\n' "$label" "$out"
}
attack() {
  local A J; A=$(python3 "$HERE/ztlab.py" token amira LT-0142); J=$(python3 "$HERE/ztlab.py" token jonas LT-0199)
  get "1 amira, compliant device, via PEP"            http://10.0.50.10:8443/payslip "Authorization: Bearer $A"
  get "2 jonas, non-compliant device, via PEP"        http://10.0.50.10:8443/payslip "Authorization: Bearer $J"
  get "3 no token, via PEP"                           http://10.0.50.10:8443/payslip
  get "4 direct to app:8080, forged X-ZT-User: ceo"   http://10.0.100.20:8080/payslip "X-ZT-User: ceo"
  get "5 direct to app:9000, forged X-ZT-User: ceo"   http://10.0.100.20:9000/payslip "X-ZT-User: ceo"
  get "6 amira token + forged X-ZT-User: ceo via PEP" http://10.0.50.10:8443/payslip "Authorization: Bearer $A" "X-ZT-User: ceo"
  mv "$RUN/posture.json" "$RUN/posture.json.off"
  get "7 posture feed down, jonas via PEP"            http://10.0.50.10:8443/payslip "Authorization: Bearer $J"
  mv "$RUN/posture.json.off" "$RUN/posture.json"
}
down() {
  pkill -f "$HERE/ztlab.py" 2>/dev/null || true
  for n in zr client pep app; do ip netns del "$n" 2>/dev/null || true; done
  rm -rf "$RUN"
}
case ${1:-} in up) up "${2:-}" ;; attack) attack ;; down) down ;; *) echo "usage: $0 up <config-dir>|attack|down"; exit 2 ;; esac
