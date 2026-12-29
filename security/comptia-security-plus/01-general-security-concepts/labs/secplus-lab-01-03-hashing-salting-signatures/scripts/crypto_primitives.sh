#!/usr/bin/env bash
# Security+ lab 01-03: hashing algorithms, symmetric vs asymmetric encryption, digital signatures, obfuscation.
# Works in a scratch directory with synthetic files; needs OpenSSL 3 and coreutils only.
# The symmetric passphrase is read from the LAB_PASSPHRASE environment variable (never hard-code it).
set -euo pipefail
WORK=${1:-$PWD/crypto-work}
mkdir -p "$WORK" && cd "$WORK"
umask 077
: "${LAB_PASSPHRASE:?export LAB_PASSPHRASE first, e.g. read -rs LAB_PASSPHRASE; export LAB_PASSPHRASE}"
step() { printf '\n=== %s ===\n' "$*"; }

printf 'Invoice 2026-118: pay 1,250.00 to account LAB-0001\n' > invoice.txt
printf 'Invoice 2026-118: pay 9,250.00 to account LAB-0001\n' > invoice-tampered.txt

step "1. Hashing algorithms: fixed-length digest, any input size"
for alg in md5 sha1 sha256 sha512 sha3-256 blake2b512; do
  d=$(openssl dgst -"$alg" -r invoice.txt | cut -d' ' -f1)
  printf '%-11s %4d bits  %s\n' "$alg" $(( ${#d} * 4 )) "${d:0:40}..."
done

step "2. Avalanche effect: one character changed"
a=$(sha256sum invoice.txt | cut -c1-64); b=$(sha256sum invoice-tampered.txt | cut -c1-64)
echo "original  $a"; echo "tampered  $b"
diffbits=0
for i in $(seq 0 15); do
  x=$(( 16#${a:i*4:4} ^ 16#${b:i*4:4} ))
  while (( x )); do diffbits=$(( diffbits + (x & 1) )); x=$(( x >> 1 )); done
done
echo "bits that differ: $diffbits of 256"

step "3. Symmetric encryption: one shared key (AES-256-CBC, key derived with PBKDF2 + random salt)"
openssl enc -aes-256-cbc -pbkdf2 -iter 600000 -salt -pass env:LAB_PASSPHRASE -in invoice.txt -out invoice.enc
head -c 16 invoice.enc | od -An -c | tr -s ' '
openssl enc -d -aes-256-cbc -pbkdf2 -iter 600000 -pass env:LAB_PASSPHRASE -in invoice.enc
LAB_PASSPHRASE=wrong openssl enc -d -aes-256-cbc -pbkdf2 -iter 600000 -pass env:LAB_PASSPHRASE \
  -in invoice.enc 2>&1 | head -1 || true

step "4. Asymmetric + symmetric = hybrid: random AES key wrapped with the recipient's public key"
openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:3072 -out bob.key 2>/dev/null
openssl pkey -in bob.key -pubout -out bob.pub
openssl rand -hex 32 > session.key
openssl enc -aes-256-cbc -pbkdf2 -salt -pass file:session.key -in invoice.txt -out invoice.hyb
openssl pkeyutl -encrypt -pubin -inkey bob.pub -pkeyopt rsa_padding_mode:oaep -in session.key -out session.key.wrapped
rm session.key
openssl pkeyutl -decrypt -inkey bob.key -pkeyopt rsa_padding_mode:oaep -in session.key.wrapped -out session.key
openssl enc -d -aes-256-cbc -pbkdf2 -pass file:session.key -in invoice.hyb
echo "wrapped key: $(stat -c %s session.key.wrapped) bytes (RSA-3072 output), payload: $(stat -c %s invoice.hyb) bytes"

step "5. Digital signature: hash signed with the sender's PRIVATE key, verified with the PUBLIC key"
openssl genpkey -algorithm ED25519 -out alice-sign.key
openssl pkey -in alice-sign.key -pubout -out alice-sign.pub
openssl pkeyutl -sign -inkey alice-sign.key -rawin -in invoice.txt -out invoice.sig
echo "signature: $(stat -c %s invoice.sig) bytes"
openssl pkeyutl -verify -pubin -inkey alice-sign.pub -rawin -in invoice.txt -sigfile invoice.sig
openssl pkeyutl -verify -pubin -inkey alice-sign.pub -rawin -in invoice-tampered.txt -sigfile invoice.sig 2>&1 | head -1 || true

step "6. Obfuscation is not encryption: no key needed to reverse it"
b64=$(base64 -w0 invoice.txt); echo "base64: ${b64:0:44}..."
echo "$b64" | base64 -d
rot=$(tr 'A-Za-z' 'N-ZA-Mn-za-m' < invoice.txt); echo "rot13 : $rot"
echo "$rot" | tr 'A-Za-z' 'N-ZA-Mn-za-m'
