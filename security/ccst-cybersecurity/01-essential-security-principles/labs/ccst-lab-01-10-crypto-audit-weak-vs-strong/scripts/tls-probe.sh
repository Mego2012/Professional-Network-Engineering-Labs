#!/usr/bin/env bash
# Minimal TLS audit with openssl s_client only (no extra tools): which protocol versions and which cipher
# families does a server accept, and what certificate does it present?
#   ./tls-probe.sh <host> [port] [sni-name]
# Run nmap --script ssl-enum-ciphers and testssl.sh as well; this script shows what those tools test underneath.
set -u
host="${1:?host}"
port="${2:-443}"
sni="${3:-${host}}"
# SECLEVEL=0 lets OUR client offer old algorithms so we can find out whether the SERVER still accepts them.
weakok='ALL:@SECLEVEL=0'

try() {   # $1 = label, rest = s_client options; prints ACCEPTED/refused
  local label="$1"; shift
  if echo | timeout 5 openssl s_client -connect "${host}:${port}" -servername "${sni}" "$@" > /tmp/tls-probe.$$ 2>&1 \
     && grep -q "Cipher is " /tmp/tls-probe.$$ && ! grep -q "Cipher is (NONE)" /tmp/tls-probe.$$; then
    printf '  %-34s ACCEPTED  %s\n' "${label}" "$(grep -m1 -o 'Cipher is .*' /tmp/tls-probe.$$)"
  else
    printf '  %-34s refused\n' "${label}"
  fi
}

echo "== Protocol versions (${host}:${port})"
try "TLS 1.0" -tls1 -cipher "${weakok}"
try "TLS 1.1" -tls1_1 -cipher "${weakok}"
try "TLS 1.2" -tls1_2 -cipher "${weakok}"
try "TLS 1.3" -tls1_3

echo "== TLS 1.2 cipher families"
try "RSA key exchange (no PFS)" -tls1_2 -cipher 'kRSA:@SECLEVEL=0'
try "CBC mode with SHA-1 MAC" -tls1_2 -cipher 'ECDHE+SHA1:DHE+SHA1:kRSA+SHA1:@SECLEVEL=0'
try "ECDHE + AES-GCM (recommended)" -tls1_2 -cipher 'ECDHE+AESGCM'
try "ECDHE + ChaCha20 (recommended)" -tls1_2 -cipher 'ECDHE+CHACHA20'

echo "== Certificate"
echo | timeout 5 openssl s_client -connect "${host}:${port}" -servername "${sni}" -cipher "${weakok}" 2>/dev/null \
  | openssl x509 -noout -subject -dates -text 2>/dev/null \
  | grep -E "subject=|notAfter|Signature Algorithm|Public-Key" | sort -u | sed 's/^ */  /'
rm -f /tmp/tls-probe.$$
