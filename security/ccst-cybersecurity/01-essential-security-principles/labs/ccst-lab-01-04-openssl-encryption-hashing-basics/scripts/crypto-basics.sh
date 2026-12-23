#!/usr/bin/env bash
# Hashing, symmetric and asymmetric encryption, signatures and a self-signed certificate with OpenSSL.
# Run on a lab VM in an empty working directory:  ./crypto-basics.sh ./crypto-lab
# The symmetric passphrase is read from the terminal (or from LAB_PASSPHRASE for unattended runs).
set -euo pipefail

work="${1:-./crypto-lab}"
mkdir -p "${work}" && cd "${work}"

if [[ -z "${LAB_PASSPHRASE:-}" ]]; then
  read -rsp "Lab passphrase for symmetric encryption: " LAB_PASSPHRASE; echo
fi
export LAB_PASSPHRASE

echo "== 1. Hashing (integrity)"
printf 'Invoice 1001: pay EUR 1,000 to account A\n' > invoice.txt
cp invoice.txt invoice-tampered.txt
sed -i 's/1,000/9,000/' invoice-tampered.txt
sha256sum invoice.txt invoice-tampered.txt
md5sum invoice.txt
sha256sum invoice.txt > SHA256SUMS
sha256sum -c SHA256SUMS

echo "== 2. Symmetric encryption (AES-256, key derived from the passphrase with PBKDF2)"
openssl enc -aes-256-cbc -pbkdf2 -iter 200000 -salt -in invoice.txt -out invoice.enc -pass env:LAB_PASSPHRASE
head -c 16 invoice.enc | od -c | head -1          # starts with "Salted__"
openssl enc -d -aes-256-cbc -pbkdf2 -iter 200000 -in invoice.enc -out invoice.dec -pass env:LAB_PASSPHRASE
cmp invoice.txt invoice.dec && echo "decrypted copy is identical"
echo "Base64 is encoding, not encryption:"
base64 invoice.txt | base64 -d

echo "== 3. Asymmetric key pairs (RSA 3072 and ECC P-256)"
openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:3072 -out bob-rsa.key 2>/dev/null
openssl pkey -in bob-rsa.key -pubout -out bob-rsa.pub
openssl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-256 -out alice-ec.key
openssl pkey -in alice-ec.key -pubout -out alice-ec.pub
chmod 600 ./*.key

echo "== 4. Encrypt TO Bob with Bob's PUBLIC key; only Bob's PRIVATE key decrypts (confidentiality)"
printf 'AES session key placeholder 0123456789abcdef\n' > session-key.txt
openssl pkeyutl -encrypt -pubin -inkey bob-rsa.pub -pkeyopt rsa_padding_mode:oaep -in session-key.txt -out session-key.rsa
openssl pkeyutl -decrypt -inkey bob-rsa.key -pkeyopt rsa_padding_mode:oaep -in session-key.rsa

echo "== 5. Alice SIGNS with her PRIVATE key; anyone verifies with her PUBLIC key (integrity, authenticity, non-repudiation)"
openssl dgst -sha256 -sign alice-ec.key -out invoice.sig invoice.txt
openssl dgst -sha256 -verify alice-ec.pub -signature invoice.sig invoice.txt
openssl dgst -sha256 -verify alice-ec.pub -signature invoice.sig invoice-tampered.txt || echo "tampered file: signature check failed (expected)"

echo "== 6. Self-signed certificate for srv1.lab.example.com"
openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -days 30 \
  -keyout srv1.key -out srv1.crt -subj "/CN=srv1.lab.example.com/O=Lab Example" \
  -addext "subjectAltName=DNS:srv1.lab.example.com,IP:10.10.20.10" 2>/dev/null
chmod 600 srv1.key
openssl x509 -in srv1.crt -noout -subject -issuer -dates -ext subjectAltName
openssl x509 -in srv1.crt -noout -fingerprint -sha256

echo "Done. Files are in $(pwd)"
