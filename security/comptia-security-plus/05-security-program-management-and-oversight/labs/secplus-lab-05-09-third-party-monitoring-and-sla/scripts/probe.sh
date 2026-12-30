#!/usr/bin/env bash
# Independent service-level probe for lab 05-09. Polls a URL every INTERVAL seconds and appends
# outage intervals (start,end) in UTC to an outages CSV compatible with tprm_tool.py.
# Usage: ./probe.sh https://10.0.105.60:8443/health outages.csv [interval_seconds]
set -euo pipefail
url="${1:?usage: $0 <url> <outages.csv> [interval]}"
out="${2:?usage: $0 <url> <outages.csv> [interval]}"
interval="${3:-30}"
[[ -f "$out" ]] || echo "start,end,source,note" > "$out"
down_since=""
while true; do
  now="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  # -k only because the lab vendor uses a self-signed certificate; never use -k against real services
  code="$(curl -sk -o /dev/null -m 5 -w '%{http_code}' "$url" || true)"
  if [[ "$code" == "200" ]]; then
    if [[ -n "$down_since" ]]; then
      echo "${down_since},${now},probe,last status ${last_code}" >> "$out"
      echo "$now UP   (outage since $down_since closed)"
      down_since=""
    fi
  else
    last_code="${code:-000}"
    if [[ -z "$down_since" ]]; then
      down_since="$now"
      echo "$now DOWN (HTTP ${last_code})"
    fi
  fi
  sleep "$interval"
done
