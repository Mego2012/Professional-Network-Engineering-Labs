#!/usr/bin/env bash
# Security+ lab 01-07: key exchange (X25519 / ECDHE) and what TLS negotiates.
# OpenSSL 3 only; uses a throw-away self-signed certificate on 127.0.0.1:8444.
set -euo pipefail
W=${1:-$PWD/kx-work}
mkdir -p "$W" && cd "$W"
umask 077
hex() { od -An -v -tx1 "$1" | tr -d ' \n'; }
step() { printf '\n=== %s ===\n' "$*"; }

step "1. Diffie-Hellman style key agreement with X25519: both sides derive the same secret"
for p in alice bob; do
  openssl genpkey -algorithm X25519 -out "$p.key"
  openssl pkey -in "$p.key" -pubout -out "$p.pub"
done
openssl pkeyutl -derive -inkey alice.key -peerkey bob.pub -out alice.secret
openssl pkeyutl -derive -inkey bob.key -peerkey alice.pub -out bob.secret
echo "alice: $(hex alice.secret)"
echo "bob  : $(hex bob.secret)"
cmp -s alice.secret bob.secret && echo "shared secret identical; only public keys crossed the network"

step "2. Derive a 256-bit session key from the shared secret (HKDF-SHA256)"
openssl kdf -keylen 32 -kdfopt digest:SHA256 -kdfopt hexkey:"$(hex alice.secret)" \
  -kdfopt info:"lab 01-07 session" HKDF | tr -d ':\n' | tr 'A-F' 'a-f' | sed 's/^/session key: /'; echo

step "3. TLS 1.3 handshake: ephemeral ECDHE key exchange, AEAD cipher"
openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -keyout srv.key -out srv.crt -days 1 \
  -subj "/CN=localhost" 2>/dev/null
openssl s_server -accept 8444 -cert srv.crt -key srv.key -www -quiet & SRV=$!
trap 'kill $SRV 2>/dev/null' EXIT; sleep 1
echo | openssl s_client -connect 127.0.0.1:8444 -tls1_3 2>/dev/null | grep -E 'Protocol|Cipher is|Server Temp Key|Peer signature type' | sed 's/^ *//' | sort -u

step "4. TLS 1.2 with static RSA key transport (no forward secrecy) vs ECDHE"
kill $SRV; sleep 1
openssl req -x509 -newkey rsa:2048 -nodes -keyout rsa.key -out rsa.crt -days 1 -subj "/CN=localhost" 2>/dev/null
openssl s_server -accept 8444 -cert rsa.crt -key rsa.key -www -quiet -cipher 'AES256-GCM-SHA384:ECDHE-RSA-AES256-GCM-SHA384' & SRV=$!
sleep 1
for c in AES256-GCM-SHA384 ECDHE-RSA-AES256-GCM-SHA384; do
  printf '%-30s ' "$c"
  echo | openssl s_client -connect 127.0.0.1:8444 -tls1_2 -cipher "$c" 2>/dev/null \
    | grep -E 'Server Temp Key' | sed 's/^ *//' || echo "Server Temp Key: none (client encrypts the premaster secret with the server's RSA key)"
done
