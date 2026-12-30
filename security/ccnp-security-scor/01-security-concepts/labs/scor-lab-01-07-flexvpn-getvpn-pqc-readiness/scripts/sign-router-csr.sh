#!/usr/bin/env bash
# Sign a router CSR (pasted from `crypto pki enroll CORP-ISSUING`) with the lab issuing CA built by
# lab 01-02 (scripts/pki-lab.sh). Prints the PEM certificate to paste into
# `crypto pki import CORP-ISSUING certificate`.
# usage: sign-router-csr.sh <pki-work-dir> <router.csr> <fqdn>
set -euo pipefail
[ $# -eq 3 ] || { echo "usage: $0 <pki-work-dir> <router.csr> <fqdn>" >&2; exit 2; }
PKI="$1"; CSR="$2"; FQDN="$3"
EXT="$(mktemp)"
trap 'rm -f "$EXT"' EXIT
cat > "$EXT" <<EOT
basicConstraints=critical,CA:FALSE
keyUsage=critical,digitalSignature,keyEncipherment
extendedKeyUsage=serverAuth,clientAuth
subjectAltName=DNS:$FQDN
crlDistributionPoints=URI:http://pki.corp.example.com/issuing.crl
EOT
openssl req -in "$CSR" -noout -verify >&2
openssl x509 -req -in "$CSR" -CA "$PKI/issuing.crt" -CAkey "$PKI/issuing.key" -CAcreateserial \
  -days 365 -extfile "$EXT" -out "${CSR%.csr}.crt" 2>/dev/null
openssl x509 -in "${CSR%.csr}.crt" -noout -subject -issuer -dates >&2
cat "${CSR%.csr}.crt"
