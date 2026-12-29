#!/usr/bin/env bash
# Lab 02-11 acceptance tests - run on PC-BR (10.2.10.40). Prints PASS/FAIL per requirement and a total.
# Needs: ping, nc (netcat-openbsd), curl, traceroute. No credentials are used.
set -u

SRV1=10.1.20.10
HQ_LAN_GW=10.1.20.1
INTERNET=198.51.100.100
pass=0; fail=0

check() {  # check "<description>" <expect: ok|blocked> <command...>
  local desc="$1" expect="$2"; shift 2
  if "$@" >/dev/null 2>&1; then got=ok; else got=blocked; fi
  if [[ "$got" == "$expect" ]]; then
    printf 'PASS  %-55s (expected %s)\n' "$desc" "$expect"; pass=$((pass + 1))
  else
    printf 'FAIL  %-55s (expected %s, got %s)\n' "$desc" "$expect" "$got"; fail=$((fail + 1))
  fi
}

check "R1  branch -> SRV1 ping"                       ok      ping -c 2 -W 2 "$SRV1"
check "R2  branch -> SRV1 HTTPS (443)"                ok      nc -z -w 3 "$SRV1" 443
check "R3  admin PC -> HQ-R1 SSH (22)"                ok      nc -z -w 3 "$HQ_LAN_GW" 22
check "R4  admin PC -> SRV1 SSH (22)"                 ok      nc -z -w 3 "$SRV1" 22
check "R5  branch -> SRV1 RDP (3389) must be blocked" blocked nc -z -w 3 "$SRV1" 3389
check "R6  branch -> Internet host ping"              ok      ping -c 2 -W 2 "$INTERNET"
echo
echo "path to SRV1 (should be 10.2.10.1 -> 10.255.0.1 -> ${SRV1}, never 203.0.113.x):"
traceroute -n -w 2 -q 1 -m 5 "$SRV1" 2>/dev/null | tail -n +2
echo
echo "TOTAL: ${pass} pass, ${fail} fail"
[[ $fail -eq 0 ]]
