#!/usr/bin/env bash
# Security+ lab 01-06: offline root CA -> issuing CA -> server, S/MIME and OCSP certificates;
# revocation with CRL and OCSP; key escrow of an encryption key to two recovery agents.
# Runs in a work directory with OpenSSL 3 only. Keys are unencrypted for the lab - never do this in production.
set -euo pipefail
LAB=$(cd "$(dirname "$0")/.." && pwd)
CNF=$LAB/configs/ca.cnf
W=${1:-$PWD/pki2}
rm -rf "$W" && mkdir -p "$W" && cd "$W"
umask 077
step() { printf '\n=== %s ===\n' "$*"; }
init_ca() { mkdir -p "$1"/{private,newcerts}; : > "$1/index.txt"; echo 1000 > "$1/serial"; echo 1000 > "$1/crlnumber"; }
gen() { openssl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-256 -out "$1" 2>/dev/null; }

step "1. Offline root CA (self-signed, 20 years, root of trust)"
init_ca root
openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:4096 -out root/private/ca.key 2>/dev/null
openssl req -config "$CNF" -new -x509 -key root/private/ca.key -days 7300 -subj "/C=US/O=Corp Example Lab/CN=Corp Example Root CA R1" \
  -extensions v3_root -out root/ca.crt
openssl x509 -in root/ca.crt -noout -subject -enddate

step "2. Issuing CA: CSR signed by the root (pathlen:0)"
init_ca issuing
gen issuing/private/ca.key
openssl req -config "$CNF" -new -key issuing/private/ca.key -subj "/C=US/O=Corp Example Lab/CN=Corp Example Issuing CA 1" -out issuing/ca.csr
CA_DIR=root openssl ca -batch -config "$CNF" -name root_ca -extensions v3_issuing -days 1825 -notext \
  -in issuing/ca.csr -out issuing/ca.crt 2>/dev/null
openssl x509 -in issuing/ca.crt -noout -subject -issuer -ext basicConstraints
cat issuing/ca.crt root/ca.crt > chain.pem

issue() { # name subject ext
  gen "$1.key"
  openssl req -config "$CNF" -new -key "$1.key" -subj "$2" ${4:+-addext "$4"} -out "$1.csr"
  CA_DIR=issuing openssl ca -batch -config "$CNF" -name issuing_ca -extensions "$3" -notext -in "$1.csr" -out "$1.crt" 2>/dev/null
}
step "3. End-entity certificates from the issuing CA"
issue www  "/CN=www.corp.example.com"  v3_server "subjectAltName=DNS:www.corp.example.com"
issue app1 "/CN=app1.corp.example.com" v3_server "subjectAltName=DNS:app1.corp.example.com"
issue ocsp "/CN=Corp Example OCSP Responder" v3_ocsp
issue amira-enc "/CN=Amira Haddad/emailAddress=amira@corp.example.com" v3_smime_enc "subjectAltName=email:amira@corp.example.com"
for c in www app1; do openssl verify -CAfile root/ca.crt -untrusted issuing/ca.crt "$c.crt"; done
openssl x509 -in www.crt -noout -ext authorityInfoAccess,crlDistributionPoints | sed 's/^ *//'

step "4. Revoke app1 (key compromise) and publish a CRL"
CA_DIR=issuing openssl ca -config "$CNF" -name issuing_ca -revoke app1.crt -crl_reason keyCompromise 2>&1 | tail -1
CA_DIR=issuing openssl ca -config "$CNF" -name issuing_ca -gencrl -out issuing.crl 2>/dev/null
CA_DIR=root openssl ca -config "$CNF" -name root_ca -gencrl -out root.crl 2>/dev/null
openssl crl -in issuing.crl -noout -lastupdate -nextupdate
openssl crl -in issuing.crl -noout -text | grep -A4 "Serial Number" | sed 's/^ *//'
cat chain.pem issuing.crl root.crl > chain-crl.pem
for c in www app1; do openssl verify -crl_check_all -CAfile chain-crl.pem "$c.crt" 2>&1 | tail -2 || true; done

step "5. OCSP responder (signed by the delegated OCSP certificate)"
openssl ocsp -index issuing/index.txt -port 8888 -rsigner ocsp.crt -rkey ocsp.key -CA issuing/ca.crt \
  -nmin 5 -ignore_err >ocsp.log 2>&1 &
OCSP_PID=$!; trap 'kill $OCSP_PID 2>/dev/null' EXIT; sleep 1
for c in www app1; do
  openssl ocsp -issuer issuing/ca.crt -cert "$c.crt" -url http://127.0.0.1:8888 -CAfile chain.pem -resp_text 2>&1 \
    | sed 's/^[[:space:]]*//' | grep -E '^(Response verify|Responder Id|Cert Status|Revocation Reason)|crt:' || true
done

step "6. Key escrow of the S/MIME encryption key to two recovery agents"
for ra in ra1 ra2; do
  gen "$ra.key"; openssl req -new -x509 -key "$ra.key" -days 365 -subj "/CN=Key Recovery Agent ${ra#ra}" -out "$ra.crt"
done
openssl pkcs12 -export -inkey amira-enc.key -in amira-enc.crt -certfile chain.pem -passout pass: -out amira-enc.p12
openssl cms -encrypt -binary -aes256 -in amira-enc.p12 -outform DER -out amira-enc.p12.escrow ra1.crt ra2.crt
openssl cms -cmsout -inform DER -in amira-enc.p12.escrow -print | grep -c 'issuerAndSerialNumber' | sed 's/^/recipients in escrow envelope: /'
openssl cms -decrypt -binary -inform DER -in amira-enc.p12.escrow -recip ra2.crt -inkey ra2.key \
  | openssl pkcs12 -passin pass: -nokeys -clcerts 2>/dev/null | openssl x509 -noout -subject
echo "Signing keys are NOT escrowed - escrowing them would break non-repudiation."
