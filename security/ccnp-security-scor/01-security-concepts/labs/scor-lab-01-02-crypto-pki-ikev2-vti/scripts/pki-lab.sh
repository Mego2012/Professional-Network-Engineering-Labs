#!/usr/bin/env bash
# Build a two-tier lab PKI (root CA -> issuing CA) and issue:
#   - IKEv2 identity certificates for HQ-R1 and BR1-R1 (digitalSignature, SAN = FQDN)
#   - a TLS server certificate for portal.corp.example.com
# Then demonstrate hashing, a TLS 1.3 handshake and certificate-chain verification.
# Lab only: keys are written unencrypted to ./pki-work; delete the directory after the lab.
set -euo pipefail
WORK="${1:-./pki-work}"
mkdir -p "$WORK" && cd "$WORK"
DAYS_CA=3650; DAYS_EE=365

ext() { # name -> extension file for an end-entity certificate
  cat > "$1.ext" <<EOT
basicConstraints=critical,CA:FALSE
keyUsage=critical,digitalSignature,keyEncipherment
extendedKeyUsage=$2
subjectAltName=DNS:$1
crlDistributionPoints=URI:http://pki.corp.example.com/issuing.crl
EOT
}

echo "== 1. Root CA (offline in production) =="
openssl req -x509 -newkey rsa:3072 -nodes -keyout root.key -out root.crt -days $DAYS_CA \
  -subj "/O=Corp Example/CN=Corp Example Root CA" \
  -addext "basicConstraints=critical,CA:TRUE" -addext "keyUsage=critical,keyCertSign,cRLSign" 2>/dev/null

echo "== 2. Issuing CA signed by the root (pathlen 0) =="
openssl req -newkey rsa:3072 -nodes -keyout issuing.key -out issuing.csr \
  -subj "/O=Corp Example/CN=Corp Example Issuing CA" 2>/dev/null
printf 'basicConstraints=critical,CA:TRUE,pathlen:0\nkeyUsage=critical,keyCertSign,cRLSign\n' > issuing.ext
openssl x509 -req -in issuing.csr -CA root.crt -CAkey root.key -CAcreateserial -days 1825 \
  -extfile issuing.ext -out issuing.crt 2>/dev/null

echo "== 3. End-entity certificates =="
for host in hq-r1.corp.example.com br1-r1.corp.example.com; do
  openssl req -newkey rsa:2048 -nodes -keyout "$host.key" -out "$host.csr" \
    -subj "/O=Corp Example/OU=VPN/CN=$host" 2>/dev/null
  ext "$host" "serverAuth,clientAuth"
  openssl x509 -req -in "$host.csr" -CA issuing.crt -CAkey issuing.key -CAcreateserial \
    -days $DAYS_EE -extfile "$host.ext" -out "$host.crt" 2>/dev/null
done
openssl req -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -keyout portal.key -out portal.csr \
  -subj "/O=Corp Example/CN=portal.corp.example.com" 2>/dev/null
ext portal.corp.example.com serverAuth
openssl x509 -req -in portal.csr -CA issuing.crt -CAkey issuing.key -CAcreateserial \
  -days $DAYS_EE -extfile portal.corp.example.com.ext -out portal.crt 2>/dev/null
cat issuing.crt root.crt > chain.pem

echo "== 4. Chain verification =="
openssl verify -CAfile root.crt -untrusted issuing.crt hq-r1.corp.example.com.crt portal.crt
openssl x509 -in hq-r1.corp.example.com.crt -noout -subject -issuer -ext subjectAltName,keyUsage,extendedKeyUsage

echo "== 5. Hashing: integrity, not confidentiality =="
printf 'transfer 100 to bob\n' > msg.txt
openssl dgst -sha256 msg.txt
printf 'transfer 900 to bob\n' > msg2.txt
openssl dgst -sha256 msg2.txt
echo "HMAC (needs a shared key):"
openssl dgst -sha256 -hmac "CHANGE_ME_LAB_ONLY" msg.txt
echo "Signature (needs the private key, verified with the certificate's public key):"
openssl dgst -sha256 -sign portal.key -out msg.sig msg.txt
openssl x509 -in portal.crt -pubkey -noout > portal.pub
openssl dgst -sha256 -verify portal.pub -signature msg.sig msg.txt

echo "== 6. TLS 1.3 handshake against a local test server =="
openssl s_server -accept 127.0.0.1:"${TLS_PORT:-8443}" -cert portal.crt -key portal.key -cert_chain issuing.crt \
  -tls1_3 -www -quiet >/dev/null 2>&1 &
SPID=$!
sleep 1
echo | openssl s_client -connect 127.0.0.1:"${TLS_PORT:-8443}" -servername portal.corp.example.com \
  -CAfile root.crt -tls1_3 -brief 2>&1 | grep -E "Protocol|Ciphersuite|Peer cert|Verification|Server Temp Key|Negotiated"
echo | openssl s_client -connect 127.0.0.1:"${TLS_PORT:-8443}" -tls1_2 2>&1 | grep -E "alert|error" | head -1
kill $SPID
echo "done - artefacts in $PWD"
