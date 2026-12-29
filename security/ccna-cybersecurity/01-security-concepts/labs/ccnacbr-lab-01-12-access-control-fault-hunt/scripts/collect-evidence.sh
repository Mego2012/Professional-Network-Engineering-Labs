#!/usr/bin/env bash
# Lab 01-12: collect access-control evidence from SRV-FILES01 into ./evidence (read-only commands). Run as root.
# Usage: sudo ./scripts/collect-evidence.sh [share]   then copy ./evidence to the analyst workstation.
set -uo pipefail
share="${1:-/srv/finance}"
out="evidence"
mkdir -p "$out"
getfacl -R -p "$share" > "$out/getfacl.txt" 2>/dev/null
find "$share" -printf '%m %u %g %p\n' | sort -k4 > "$out/modes.txt"
for g in finance-rw finance-ro finance-admin auditors web-support contractors; do getent group "$g"; done > "$out/groups.txt"
cat /etc/sudoers.d/* > "$out/sudoers.txt" 2>/dev/null
nft list ruleset > "$out/nft.txt" 2>&1
(aa-status 2>&1 || echo "aa-status unavailable") > "$out/aa-status.txt"
(auditctl -l 2>&1 || echo "auditctl unavailable") > "$out/auditctl.txt"
grep -v '^\s*#' /etc/security/time.conf | sed '/^\s*$/d' > "$out/time.conf.txt"
(grep -H 'pam_time' /etc/pam.d/* 2>/dev/null || echo "no pam_time.so in /etc/pam.d") > "$out/pam_time.txt"
ls -l "$out"
