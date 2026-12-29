#!/usr/bin/env bash
# Lab 02-05: build a two-tier lab PKI with OpenSSL 3.x and produce every PKCS object the lab inspects.
#   Root CA (self-signed, offline) -> Issuing CA -> server certificate for web1.corp.example.com
# Usage: P12_PASS must be set (the script prompts if it is not):  bash build_lab_pki.sh ./pki
set -euo pipefail

OUT=${1:-./pki}
if [[ -z "${P12_PASS:-}" ]]; then
  read -r -s -p "Password to protect the PKCS#12 bundle (lab only): " P12_PASS; echo
fi
export P12_PASS
mkdir -p "$OUT" && cd "$OUT"

# 1. Root CA: EC P-384 key, self-signed, CA:TRUE, 10 years
openssl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-384 -out root.key
openssl req -x509 -new -key root.key -sha384 -days 3650 -subj "/C=US/O=Corp Example Lab/CN=Corp Example Lab Root CA" \
  -addext "basicConstraints=critical,CA:TRUE" -addext "keyUsage=critical,keyCertSign,cRLSign" -out root.crt

# 2. Issuing CA: CSR (PKCS#10) signed by the root, pathlen 0
openssl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-256 -out issuing.key
openssl req -new -key issuing.key -subj "/C=US/O=Corp Example Lab/CN=Corp Example Lab Issuing CA 1" -out issuing.csr
cat > issuing.ext <<'EXT'
basicConstraints=critical,CA:TRUE,pathlen:0
keyUsage=critical,keyCertSign,cRLSign
subjectKeyIdentifier=hash
authorityKeyIdentifier=keyid
crlDistributionPoints=URI:http://pki.corp.example.com/issuing1.crl
EXT
openssl x509 -req -in issuing.csr -CA root.crt -CAkey root.key -CAcreateserial -sha384 -days 1825 -extfile issuing.ext -out issuing.crt

# 3. Server: RSA 2048 key, PKCS#10 CSR with SAN, certificate signed by the issuing CA (397 days)
openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -out web1.key
openssl req -new -key web1.key -subj "/C=US/O=Corp Example Lab/CN=web1.corp.example.com" \
  -addext "subjectAltName=DNS:web1.corp.example.com,DNS:www.corp.example.com,IP:10.20.100.10" -out web1.csr
cat > web1.ext <<'EXT'
basicConstraints=critical,CA:FALSE
keyUsage=critical,digitalSignature,keyEncipherment
extendedKeyUsage=serverAuth
subjectAltName=DNS:web1.corp.example.com,DNS:www.corp.example.com,IP:10.20.100.10
subjectKeyIdentifier=hash
authorityKeyIdentifier=keyid
authorityInfoAccess=OCSP;URI:http://ocsp.corp.example.com,caIssuers;URI:http://pki.corp.example.com/issuing1.crt
crlDistributionPoints=URI:http://pki.corp.example.com/issuing1.crl
EXT
openssl x509 -req -in web1.csr -CA issuing.crt -CAkey issuing.key -CAcreateserial -sha256 -days 397 -extfile web1.ext -out web1.crt

# 4. Chain file, PKCS#12 bundle (key + cert + chain, password-protected), PKCS#7 (certs only), DER copy
cat web1.crt issuing.crt > web1-chain.pem
openssl pkcs12 -export -inkey web1.key -in web1.crt -certfile issuing.crt -name web1 -passout env:P12_PASS -out web1.p12
openssl crl2pkcs7 -nocrl -certfile web1-chain.pem -out web1-chain.p7b
openssl x509 -in web1.crt -outform DER -out web1.der
chmod 600 ./*.key web1.p12
echo "PKI built in $(pwd)"; ls -1
