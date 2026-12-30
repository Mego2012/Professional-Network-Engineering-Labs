#!/usr/bin/env bash
# ztna_probe.sh - measure private-access health from a client: N requests, success ratio, connector spread.
# Usage (CL1): ./ztna_probe.sh 20 /etc/ssl/lab/cl1-device.crt /etc/ssl/lab/cl1-device.key cookies.txt
# cookies.txt = an exported _oauth2_proxy session cookie (log in once with a browser, export with a cookie add-on)
set -euo pipefail
N=${1:-20}; CERT=${2:?device cert}; KEY=${3:?device key}; JAR=${4:?cookie jar}
URL=https://app1.ztna.example.com/
ok=0; fail=0
for _ in $(seq 1 "$N"); do
  code=$(curl -s -o /dev/null -w '%{http_code}' --cert "$CERT" --key "$KEY" -b "$JAR" --max-time 8 "$URL" || true)
  if [ "$code" = "200" ]; then ok=$((ok+1)); else fail=$((fail+1)); echo "request failed: HTTP $code"; fi
done
echo "success: $ok/$N  failed: $fail"
[ "$fail" -eq 0 ]
