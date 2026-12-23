#!/usr/bin/env bash
# inject-faults.sh - instructor helper for lab 05-06: makes a WORKING COPY of the evidence with a tampered file,
# so learners must notice the hash mismatch before analysing. The original evidence folder is never changed.
# Usage: bash inject-faults.sh ../data/evidence /cases/2026-003/received
set -euo pipefail
SRC="${1:?original evidence dir}"; DST="${2:?working copy dir}"
[[ ! -e "$DST" ]] || { echo "refusing to overwrite $DST" >&2; exit 3; }
mkdir -p "$DST"
cp -p "$SRC"/* "$DST"/
chmod u+w "$DST"/app01-auth.log
# Someone 'tidied' the log: the useradd line was removed (anti-forensics or careless handling)
sed -i '/useradd\[3001\]/d' "$DST"/app01-auth.log
echo "Working copy with one tampered file created in $DST (SHA256SUMS left unchanged)."
