#!/usr/bin/env bash
# Build a two-tier lab PKI (offline root -> issuing CA -> TLS server certificate), revoke a certificate
# and publish CRLs. For learning, all steps can run in one directory; in the lab, the ROOT steps run on the
# offline VM CA-ROOT and only CSR/certificate files are copied between machines.
#
# Usage: ./build-two-tier-pki.sh <work-dir> <configs-dir>
#   CA key passphrases are read from ROOT_CA_PASS / ISSUING_CA_PASS or prompted (never stored in files).
set -euo pipefail

work="${1:?work directory}"
cfg="$(cd "${2:?configs directory}" && pwd)"
mkdir -p "${work}" && cd "${work}"

if [[ -z "${ROOT_CA_PASS:-}" ]]; then read -rsp "Root CA key passphrase: " ROOT_CA_PASS; echo; fi
if [[ -z "${ISSUING_CA_PASS:-}" ]]; then read -rsp "Issuing CA key passphrase: " ISSUING_CA_PASS; echo; fi
export ROOT_CA_PASS ISSUING_CA_PASS

init_ca() {   # $1 = directory
  mkdir -p "$1"/{private,newcerts}
  chmod 700 "$1/private"
  : > "$1/index.txt"
  echo 1000 > "$1/serial"
  echo 1000 > "$1/crlnumber"
}

echo "== [CA-ROOT, offline] root key (ECDSA P-384, encrypted with AES-256) and self-signed root certificate"
init_ca root
cp "${cfg}/root-ca.cnf" root/
( cd root
  openssl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-384 -aes-256-cbc \
    -pass env:ROOT_CA_PASS -out private/root-ca.key
  openssl req -config root-ca.cnf -new -x509 -days 3650 -sha384 -extensions v3_root \
    -key private/root-ca.key -passin env:ROOT_CA_PASS -out root-ca.crt )

echo "== [CA-ISSUE] issuing CA key and certificate signing request (CSR)"
init_ca issuing
cp "${cfg}/issuing-ca.cnf" issuing/
( cd issuing
  openssl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-256 -aes-256-cbc \
    -pass env:ISSUING_CA_PASS -out private/issuing-ca.key
  openssl req -config issuing-ca.cnf -new -key private/issuing-ca.key \
    -passin env:ISSUING_CA_PASS -out issuing-ca.csr )

echo "== [CA-ROOT, offline] root signs the issuing CA (copy issuing-ca.csr in, issuing-ca.crt out)"
( cd root
  openssl ca -batch -config root-ca.cnf -extensions v3_issuing_ca -days 1825 \
    -passin env:ROOT_CA_PASS -in ../issuing/issuing-ca.csr -out ../issuing/issuing-ca.crt -notext )
cat issuing/issuing-ca.crt root/root-ca.crt > ca-chain.crt

echo "== [WEB1] server key and CSR with subjectAltName"
mkdir -p web1/private && chmod 700 web1/private
openssl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-256 -out web1/private/web1.key
chmod 600 web1/private/web1.key
openssl req -new -key web1/private/web1.key -subj "/O=Lab Example/CN=web1.lab.example.com" \
  -addext "subjectAltName=DNS:web1.lab.example.com,IP:10.10.20.10" -out web1/web1.csr

echo "== [CA-ISSUE] review the request, then sign it as a TLS server certificate"
openssl req -in web1/web1.csr -noout -subject
openssl req -in web1/web1.csr -noout -text | grep -A1 "Subject Alternative Name"
( cd issuing
  openssl ca -batch -config issuing-ca.cnf -extensions v3_server \
    -passin env:ISSUING_CA_PASS -in ../web1/web1.csr -out ../web1/web1.crt -notext )
cat web1/web1.crt issuing/issuing-ca.crt > web1/web1-chain.crt

echo "== Verify the chain (trust anchor = root only; the issuing CA is an untrusted intermediate)"
openssl verify -CAfile root/root-ca.crt -untrusted issuing/issuing-ca.crt web1/web1.crt

echo "== Issue a second certificate, then revoke it (key compromise) and publish the CRL"
openssl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-256 -out web1/private/old-web.key
openssl req -new -key web1/private/old-web.key -subj "/O=Lab Example/CN=old-web.lab.example.com" \
  -addext "subjectAltName=DNS:old-web.lab.example.com" -out web1/old-web.csr
( cd issuing
  openssl ca -batch -config issuing-ca.cnf -extensions v3_server \
    -passin env:ISSUING_CA_PASS -in ../web1/old-web.csr -out ../web1/old-web.crt -notext
  openssl ca -config issuing-ca.cnf -revoke ../web1/old-web.crt -crl_reason keyCompromise \
    -passin env:ISSUING_CA_PASS
  openssl ca -config issuing-ca.cnf -gencrl -passin env:ISSUING_CA_PASS -out issuing-ca-1.crl )
( cd root
  openssl ca -config root-ca.cnf -gencrl -passin env:ROOT_CA_PASS -out root-ca.crl )
cat issuing/issuing-ca-1.crl root/root-ca.crl > crl-chain.pem

echo "== Check both certificates against the CRLs"
openssl verify -crl_check_all -CAfile ca-chain.crt -CRLfile crl-chain.pem web1/web1.crt
openssl verify -crl_check_all -CAfile ca-chain.crt -CRLfile crl-chain.pem web1/old-web.crt \
  || echo "old-web.crt is rejected as revoked (expected)"

echo "== Inspect what was built"
openssl x509 -in web1/web1.crt -noout -subject -issuer -serial -dates -ext subjectAltName,keyUsage,extendedKeyUsage
openssl crl -in issuing/issuing-ca-1.crl -noout -text | grep -A3 "Revoked Certificates"
echo "Done. Root key belongs OFFLINE: move root/private to removable media and delete it from this VM."
