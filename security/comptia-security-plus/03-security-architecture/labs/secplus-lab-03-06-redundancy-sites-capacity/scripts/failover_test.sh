#!/usr/bin/env bash
# Security+ lab 03-06: failover test - send one request every 0.2 s through HAProxy, kill web1, drain web2,
# bring both back, and count which server answered and how many requests failed.
# Usage: bash failover_test.sh            (from the lab folder; needs haproxy, python3, curl)
set -euo pipefail
cd "$(dirname "$0")/.."
WORK=$(mktemp -d); trap 'kill $(jobs -p) 2>/dev/null; rm -rf "$WORK"' EXIT
for n in 1 2 3; do (cd "$WORK" && exec python3 "$OLDPWD/scripts/backend.py" "web$n" "900$n") & done
sleep 0.5
haproxy -f configs/haproxy-lab.conf -db >"$WORK/haproxy.log" 2>&1 &
sleep 2
phase() { # label seconds
  local ok=0 fail=0 who
  declare -A seen=()
  for _ in $(seq 1 $(( $2 * 5 ))); do
    if who=$(curl -s -f -m 1 http://127.0.0.1:8080/); then ok=$((ok+1)); seen[$who]=$(( ${seen[$who]:-0} + 1 )); else fail=$((fail+1)); fi
    sleep 0.2
  done
  printf '%-34s ok=%-3s failed=%-3s served-by:' "$1" "$ok" "$fail"
  for k in $(printf '%s\n' "${!seen[@]}" | sort); do printf ' %s=%s' "$k" "${seen[$k]}"; done; echo
}
phase "1 normal (web1+web2)" 4
pkill -f "backend.py web1 9001"
phase "2 web1 process killed" 4
touch "$WORK/web2.down"
phase "3 web2 health check fails -> backup" 4
rm "$WORK/web2.down"; (cd "$WORK" && exec python3 "$OLDPWD/scripts/backend.py" web1 9001) &
phase "4 web1 and web2 restored" 5
echo "--- haproxy state changes ---"
grep -E "is (DOWN|UP)" "$WORK/haproxy.log" | sed -E 's/^.*Server /Server /; s/, check duration.*//' | awk '!seen[$0]++'
