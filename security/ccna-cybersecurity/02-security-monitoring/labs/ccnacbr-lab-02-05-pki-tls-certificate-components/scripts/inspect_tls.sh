#!/usr/bin/env bash
# Lab 02-05: inspect the lab PKI objects and negotiate TLS 1.2 and TLS 1.3 locally (127.0.0.1 only).
# Usage: bash inspect_tls.sh ./pki      (run build_lab_pki.sh first; P12_PASS is asked for if not set)
set -euo pipefail
cd "${1:-./pki}"
if [[ -z "${P12_PASS:-}" ]]; then
  read -r -s -p "PKCS#12 password used when the PKI was built: " P12_PASS; echo
fi
export P12_PASS

echo "== X.509 fields of web1.crt"
openssl x509 -in web1.crt -noout -subject -issuer -serial -dates -ext subjectAltName,keyUsage,extendedKeyUsage,basicConstraints
openssl x509 -in web1.crt -noout -text | grep -E "Version:|Signature Algorithm:|Public Key Algorithm:|Public-Key:" | sort -u
openssl x509 -in web1.crt -noout -fingerprint -sha256

echo "== PKCS#10 request"
openssl req -in web1.csr -noout -verify -subject 2>&1

echo "== Chain validation (root as trust anchor, issuing CA as untrusted intermediate)"
openssl verify -CAfile root.crt -untrusted issuing.crt web1.crt
openssl verify -CAfile root.crt web1.crt 2>&1 | grep -E "^error" || true

echo "== PKCS#12 and PKCS#7 contents"
openssl pkcs12 -in web1.p12 -passin env:P12_PASS -nokeys -clcerts 2>/dev/null | grep -E "^(subject|issuer)"
openssl pkcs12 -in web1.p12 -passin env:P12_PASS -info -noout 2>&1 | head -3
openssl pkcs7 -in web1-chain.p7b -print_certs -noout | grep subject

echo "== TLS handshakes"
openssl s_server -accept 127.0.0.1:8443 -cert web1.crt -key web1.key -cert_chain issuing.crt -www -quiet &
SERVER=$!
trap 'kill $SERVER 2>/dev/null || true' EXIT
sleep 1
for v in -tls1_3 -tls1_2; do
  echo | openssl s_client -connect 127.0.0.1:8443 -servername web1.corp.example.com -CAfile root.crt "$v" -brief 2>&1 \
    | grep -E "Protocol version|Ciphersuite|Peer certificate|Server Temp Key|Verification" || true
done
echo "== Client offers only a static-RSA suite (no ephemeral key exchange, no forward secrecy)"
echo | openssl s_client -connect 127.0.0.1:8443 -CAfile root.crt -tls1_2 -cipher AES128-SHA -brief 2>&1 \
  | grep -E "Protocol version|Ciphersuite|Server Temp Key|alert|error" || true
