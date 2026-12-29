#!/usr/bin/env bash
# HARMLESS botnet-beacon SIMULATION: an HTTP "check-in" to the lab C2 simulator every INTERVAL seconds with optional
# jitter. It downloads nothing and executes nothing. Run on FS1; stop with Ctrl+C.
#   ./sim-beacon.sh 198.51.100.50 30 5 40     # server, interval s, jitter s, number of check-ins
set -euo pipefail
c2="${1:-198.51.100.50}"
interval="${2:-30}"
jitter="${3:-0}"
count="${4:-40}"
for ((i = 1; i <= count; i++)); do
  curl -s -o /dev/null -m 5 -A "lab-beacon/1.0" "http://${c2}:8080/checkin?id=$(hostname)&seq=${i}" || true
  sleep $((interval + (jitter > 0 ? RANDOM % (2 * jitter + 1) - jitter : 0)))
done
