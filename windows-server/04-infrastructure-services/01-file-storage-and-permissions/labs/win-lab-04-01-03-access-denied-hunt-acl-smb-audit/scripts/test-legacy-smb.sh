#!/usr/bin/env bash
# test-legacy-smb.sh - reproduces the legacy reporting job on LNX01 (lab 04-01-03).
# Usage: ./test-legacy-smb.sh [--modern]
#   default : pins SMB 2.1 like the legacy application (no SMB encryption possible)
#   --modern: lets smbclient negotiate SMB 3.1.1 (encryption supported)
# smbclient prompts for the password of CORP\svc-report - nothing is stored in this script.
# Static review only - not executed on an emulator.
set -euo pipefail

SERVER="${SERVER:-srv-fs01.corp.example.com}"
SHARE="${SHARE:-Projects}"
ACCOUNT="${ACCOUNT:-CORP/svc-report}"

opts=(--option='client max protocol=SMB2_10')
if [[ "${1:-}" == "--modern" ]]; then
  opts=(--option='client max protocol=SMB3' --option='client smb encrypt=desired')
fi

command -v smbclient >/dev/null || { echo "install smbclient: sudo apt-get install -y smbclient" >&2; exit 1; }

echo "== $(date -Is) listing //$SERVER/$SHARE/Reports as $ACCOUNT (${opts[*]})"
smbclient "//$SERVER/$SHARE" -U "$ACCOUNT" "${opts[@]}" -c 'cd Reports; ls' || {
  rc=$?
  echo "smbclient failed (exit $rc) - note the NT_STATUS code above" >&2
  exit "$rc"
}
