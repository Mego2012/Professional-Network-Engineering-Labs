#!/usr/bin/env bash
# check-linux-agent.sh - read-only status of Network Agent for Linux and KES for Linux.
#
# Lab: ksc-lab-02-02-ip-discovery-tagging-linux-agents. Validation status: static review.
# Prints service state, the klnagchk connection check, KES application information and the
# TCP session to the Administration Server. Paths and service names follow the KSC/KES for
# Linux help (Network Agent 64-bit: /opt/kaspersky/klnagent64, service klnagent64; KES for
# Linux: service kesl, CLI kesl-control); verify them for your versions.
#
# Usage: sudo ./check-linux-agent.sh [KSC_FQDN]
set -u

KSC="${1:-KSC01.corp.example.com}"
KLNAGCHK="/opt/kaspersky/klnagent64/bin/klnagchk"

echo "=== Services ==="
for svc in klnagent64 kesl; do
    printf '%-12s %s\n' "$svc" "$(systemctl is-active "$svc" 2>/dev/null || true)"
done

echo "=== Name resolution ==="
getent hosts "$KSC" || echo "$KSC does not resolve"

echo "=== TCP sessions to port 13000 ==="
ss -Htn state established '( dport = :13000 )' || true

echo "=== klnagchk ==="
if [ -x "$KLNAGCHK" ]; then
    "$KLNAGCHK"
else
    echo "klnagchk not found at $KLNAGCHK (Network Agent not installed?)"
fi

echo "=== KES for Linux ==="
if command -v kesl-control >/dev/null 2>&1; then
    kesl-control --app-info
else
    echo "kesl-control not found (KES for Linux not installed?)"
fi
