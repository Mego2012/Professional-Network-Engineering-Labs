#!/usr/bin/env bash
# Lab win-lab-03-01-02-dns-split-brain-delegation - external (Internet) view checks from EXT01.
# Usage: bash test-external-view.sh [edge-dmz-ip]   (default 203.0.113.53)
# Requires: dig (Ubuntu package bind9-dnsutils). Static review only - not executed on an emulator.
set -u

SERVER="${1:-203.0.113.53}"
fail=0

check() {
    local name="$1" ok="$2" detail="$3"
    if [ "$ok" = "yes" ]; then printf 'PASS  %-34s %s\n' "$name" "$detail"
    else printf 'FAIL  %-34s %s\n' "$name" "$detail"; fail=1; fi
}

www=$(dig +short +time=2 +tries=1 www.portal.example.net A @"$SERVER" | head -n1)
[ "$www" = "203.0.113.80" ] && ok=yes || ok=no
check "Public view www.portal" "$ok" "-> ${www:-none}"

status=$(dig +time=2 +tries=1 www.example.org A @"$SERVER" | awk '/status:/ {gsub(",","",$6); print $6}')
[ "$status" = "REFUSED" ] && ok=yes || ok=no
check "Recursion refused on DMZ" "$ok" "status ${status:-timeout}"

axfr=$(dig +time=3 +tries=1 axfr branch.corp.example.com @"$SERVER" | grep -c 'IN[[:space:]]*SOA')
[ "$axfr" -eq 0 ] && ok=yes || ok=no
check "AXFR not served on DMZ" "$ok" "SOA records received: $axfr"

mal=$(dig +short +time=2 +tries=1 test.malware.example A @"$SERVER")
[ -z "$mal" ] && ok=yes || ok=no
check "Blocked domain gets no answer" "$ok" "${mal:-no answer}"

exit "$fail"
