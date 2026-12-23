#!/usr/bin/env bash
# Create a throw-away lab CA and a RADIUS server certificate for lab encor-lab-13-03.
# Usage: ./make-lab-ca.sh [output-dir]     (default ./lab-pki)
# The private keys are written unencrypted with mode 600: lab use only, never commit them.
# Static review only - not executed.
set -euo pipefail

OUT="${1:-./lab-pki}"
SERVER_NAME="radius.lab.example.com"
mkdir -p "$OUT"
cd "$OUT"
umask 077

openssl req -x509 -newkey rsa:3072 -sha256 -days 365 -nodes \
    -keyout ca.key -out ca.pem -subj "/O=Lab/CN=Lab13 Wireless Test CA" \
    -addext "basicConstraints=critical,CA:TRUE" \
    -addext "keyUsage=critical,keyCertSign,cRLSign"

openssl req -newkey rsa:3072 -sha256 -nodes \
    -keyout server.key -out server.csr -subj "/O=Lab/CN=${SERVER_NAME}"

cat > server.ext <<EXT
basicConstraints=CA:FALSE
keyUsage=critical,digitalSignature,keyEncipherment
extendedKeyUsage=serverAuth
subjectAltName=DNS:${SERVER_NAME}
EXT

openssl x509 -req -in server.csr -CA ca.pem -CAkey ca.key -CAcreateserial \
    -days 365 -sha256 -extfile server.ext -out server.pem

openssl verify -CAfile ca.pem server.pem
chmod 644 ca.pem server.pem
echo "Created $(pwd)/ca.pem, server.pem and server.key"
