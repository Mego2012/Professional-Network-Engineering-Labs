#!/usr/bin/env bash
# Simulated vendor API on VENDOR01 (lab 05-09): HTTPS health endpoint on TCP 8443 with a self-signed
# certificate. Stop it (Ctrl+C) to create an outage; start it again to recover.
set -euo pipefail
dir="$(mktemp -d)"
cd "$dir"
openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -days 30 \
  -keyout key.pem -out cert.pem -subj "/CN=api.vendor.example.com" 2>/dev/null
echo "ok" > health
exec openssl s_server -accept 8443 -cert cert.pem -key key.pem -WWW -quiet
