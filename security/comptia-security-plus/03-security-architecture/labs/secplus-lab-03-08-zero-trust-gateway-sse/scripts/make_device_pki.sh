#!/usr/bin/env bash
# Security+ lab 03-08: device CA, gateway certificate, and one client certificate per device (CN = inventory id).
# Usage: bash make_device_pki.sh <pki-dir>
set -euo pipefail
D=${1:?pki dir}; mkdir -p "$D"; cd "$D"
openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -keyout device-ca.key -out device-ca.crt \
  -days 365 -subj "/O=Corp Example/CN=Corp Example Device CA" 2>/dev/null
openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -keyout gateway.key -out gateway.crt -days 90 \
  -subj "/CN=zt.corp.example.com" -addext "subjectAltName=DNS:zt.corp.example.com,IP:127.0.0.1" 2>/dev/null
for dev in LT-0142 LT-0150 LT-0199 LT-0160 PHONE-07; do
  openssl req -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -keyout "$dev.key" -out "$dev.csr" -subj "/CN=$dev" 2>/dev/null
  openssl x509 -req -in "$dev.csr" -CA device-ca.crt -CAkey device-ca.key -CAcreateserial -days 30 \
    -extfile <(printf 'extendedKeyUsage=clientAuth\nkeyUsage=digitalSignature') -out "$dev.crt" 2>/dev/null
  rm "$dev.csr"
done
# a certificate from a CA the gateway does not trust (personal device with a self-made cert)
openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -keyout rogue.key -out rogue.crt -days 30 -subj "/CN=LT-0142" 2>/dev/null
chmod 600 ./*.key
ls
