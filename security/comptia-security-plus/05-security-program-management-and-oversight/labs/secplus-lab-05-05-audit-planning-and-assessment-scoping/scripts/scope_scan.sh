#!/usr/bin/env bash
# Scope-guarded nmap wrapper for lab 05-05. Refuses any target not listed in the rules of engagement.
# Usage: ./scope_scan.sh <target-ip> [nmap options...]
set -euo pipefail
ALLOWED=("10.0.150.20")
target="${1:?usage: $0 <target-ip> [nmap options]}"
shift
ok=no
for a in "${ALLOWED[@]}"; do [[ "$target" == "$a" ]] && ok=yes; done
if [[ "$ok" != yes ]]; then
  echo "REFUSED: $target is not in scope (allowed: ${ALLOWED[*]})" >&2
  exit 3
fi
log="scan-$(date +%Y%m%dT%H%M%S).log"
echo "$(date -Is) $USER nmap $* $target" >> scan-audit.log
nmap "$@" "$target" | tee "$log"
