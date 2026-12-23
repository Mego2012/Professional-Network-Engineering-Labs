#!/usr/bin/env bash
# generate-auth-failures.sh - produce failed SSH and SMB log-ins against LAB hosts only (labs 05-01, 05-07).
# Requires: sshpass, smbclient on ATT01. Targets must be in 10.0.110.0/24.
# Usage: generate-auth-failures.sh ssh 10.0.110.31 [count]
#        generate-auth-failures.sh smb 10.0.110.21 [count]
set -euo pipefail
mode="${1:?ssh|smb}"; target="${2:?target ip}"; count="${3:-8}"
[[ "$target" == 10.0.110.* ]] || { echo "REFUSED: $target is outside the lab range 10.0.110.0/24" >&2; exit 3; }
WRONG="CHANGE_ME_LAB_ONLY"   # deliberately wrong lab password

for i in $(seq 1 "$count"); do
  case "$mode" in
    ssh) sshpass -p "$WRONG" ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
           -o PubkeyAuthentication=no -o ConnectTimeout=5 "labuser$((i % 3))@$target" true 2>/dev/null || true ;;
    smb) smbclient -L "//$target" -U "fakeuser%$WRONG" -m SMB3 >/dev/null 2>&1 || true ;;
    *) echo "unknown mode $mode" >&2; exit 2 ;;
  esac
  sleep 1
done
echo "$(date -u +%FT%TZ) sent $count failed $mode log-ins to $target"
