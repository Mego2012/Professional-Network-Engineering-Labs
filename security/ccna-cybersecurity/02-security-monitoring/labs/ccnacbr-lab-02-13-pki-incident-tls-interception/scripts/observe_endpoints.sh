#!/usr/bin/env bash
# Lab 02-13: serve the four identities of web1.corp.example.com on 127.0.0.1:9551-9554 (TLS 1.2 so a sensor can
# read the certificates), then, for each, record what a managed client and an analyst would see.
# Usage: bash observe_endpoints.sh ./incident
set -uo pipefail
cd "${1:-./incident}" || exit 1
H=web1.corp.example.com
pids=()
trap 'kill "${pids[@]}" 2>/dev/null' EXIT
port=9551
for id in direct inspect rogue misissued; do
  openssl s_server -accept "127.0.0.1:$port" -www -quiet -tls1_2 -cert "$id-chain.pem" -key "$id.key" -cert_chain "$id-cas.pem" \
    >/dev/null 2>&1 & pids+=($!)
  port=$((port + 1))
done
sleep 1
# managed clients trust the corporate root; the inspection CA chains to it
pin() { openssl x509 -pubkey -noout | openssl pkey -pubin -outform DER 2>/dev/null | openssl dgst -sha256 -binary | base64; }
port=9551
printf '%-6s %-10s %-31s %-11s %-45s %-9s %s\n' port id "issuer CN of leaf" "leaf AKI" "leaf SPKI sha256 pin" "verify" "verify+CRL"
for id in direct inspect rogue misissued; do
  chain=$(echo | timeout 10 openssl s_client -connect "127.0.0.1:$port" -servername "$H" -showcerts 2>/dev/null \
          | sed -n '/BEGIN CERT/,/END CERT/p')
  leaf=$(printf '%s\n' "$chain" | awk '/BEGIN CERT/{n++} n==1')
  rest=$(printf '%s\n' "$chain" | awk '/BEGIN CERT/{n++} n>1')
  printf '%s\n' "$rest" > /tmp/lab0213-untrusted.$$
  issuer=$(printf '%s\n' "$leaf" | openssl x509 -noout -issuer -nameopt multiline | awk -F' = ' '/commonName/{print $2}')
  v1=$(printf '%s\n' "$leaf" | openssl verify -CAfile trust/corp-trust.pem -untrusted /tmp/lab0213-untrusted.$$ -verify_hostname "$H" 2>&1 \
       | grep -oE 'OK$|error [0-9]+' | head -1)
  cat trust/corp-trust.pem trust/issuing1.crl trust/inspection-ca.crl > /tmp/lab0213-crl.$$
  v2=$(printf '%s\n' "$leaf" | openssl verify -CAfile /tmp/lab0213-crl.$$ -untrusted /tmp/lab0213-untrusted.$$ -crl_check \
       -verify_hostname "$H" 2>&1 | grep -oE 'OK$|error [0-9]+ at [0-9]+ depth lookup: [a-z ]+' | head -1)
  aki=$(printf '%s\n' "$leaf" | openssl x509 -noout -ext authorityKeyIdentifier 2>/dev/null | tail -1 | tr -d ' :' | cut -c1-8)
  printf '%-6s %-10s %-31s %-11s %-45s %-9s %s\n' "$port" "$id" "$issuer" "${aki,,}..." "$(printf '%s\n' "$leaf" | pin)" "$v1" "$v2"
  port=$((port + 1))
done
rm -f /tmp/lab0213-untrusted.$$ /tmp/lab0213-crl.$$
