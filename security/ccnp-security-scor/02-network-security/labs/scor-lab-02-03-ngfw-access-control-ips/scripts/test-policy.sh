#!/usr/bin/env bash
# Start small TCP listeners and test each flow of the policy matrix. Prints PASS/FAIL per expectation.
set -uo pipefail
start() { ip netns exec "$1" python3 "$(dirname "$0")/listen.py" "$3" "$2" >/dev/null 2>&1 & echo $! >> /tmp/lab-acp-pids; }
: > /tmp/lab-acp-pids
start lab-dmz 80 172.16.100.10; start lab-dmz 443 172.16.100.10; start lab-dmz 22 172.16.100.10
start lab-in 22 10.0.10.10; start lab-out 80 203.0.113.10; start lab-out 8080 198.51.100.66
sleep 1
check() { # ns url-host port expect description [src]
  local src=()
  [ -n "${6:-}" ] && src=(--interface "$6")
  if ip netns exec "$1" curl -s -o /dev/null --noproxy "*" --max-time 2 "${src[@]}" "http://$2:$3/"; then got=allow; else got=block; fi
  if [ "$got" = "$4" ]; then r=PASS; else r=FAIL; fi
  printf '%s  %-6s expected %-5s %s\n' "$r" "$got" "$4" "$5"
}
check lab-in  172.16.100.10 80   allow "inside  -> dmz web :80        (R1)"
check lab-in  172.16.100.10 22   block "inside  -> dmz ssh :22        (default)"
check lab-in  203.0.113.10  80   allow "inside  -> internet web :80   (R2)"
check lab-in  198.51.100.66 8080 block "inside  -> TI-listed host     (SI)"
check lab-out 172.16.100.10 443  allow "outside -> dmz :443           (R3)"
check lab-out 172.16.100.10 80   block "outside -> dmz :80            (default)"
check lab-dmz 10.0.10.10    22   block "dmz     -> inside ssh         (R4)"
check lab-out 10.0.10.10    22   block "outside -> inside             (default)"
xargs -r kill < /tmp/lab-acp-pids 2>/dev/null; rm -f /tmp/lab-acp-pids
echo "--- rule counters"
ip netns exec lab-fw nft list chain inet acp forward | grep -E "counter packets [1-9]" | sed -E 's/^\s+//' | cut -c1-110
