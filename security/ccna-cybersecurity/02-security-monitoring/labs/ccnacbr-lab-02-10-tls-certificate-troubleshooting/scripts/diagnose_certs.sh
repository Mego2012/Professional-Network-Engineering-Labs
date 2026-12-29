#!/usr/bin/env bash
# Lab 02-10: verify every certificate case the way a TLS client would and print the first error.
# Usage: bash diagnose_certs.sh ./cases [hostname]
set -uo pipefail
DIR=${1:-./cases}
HOST=${2:-web1.corp.example.com}
cd "$DIR" || exit 1
cat root.pem issuing.crl > crl-bundle.pem
printf '%-22s %-60s %s\n' "case" "openssl verify result" "key / signature"
for c in case*-good.pem case*-expired.pem case*-notyet.pem case*-wrongname.pem case*-selfsigned.pem \
         case*-clientauth.pem case*-weakkey.pem case*-nochain.pem case*-revoked.pem case*-cnonly.pem; do
  [[ "$c" == *-chain.pem ]] && continue
  # what the client receives: the server's chain file (leaf + intermediate, or the leaf alone for case08)
  untrusted=(-untrusted "${c%.pem}-chain.pem")
  res=$(openssl verify -CAfile crl-bundle.pem "${untrusted[@]}" -crl_check -purpose sslserver \
        -verify_hostname "$HOST" -auth_level 2 "$c" 2>&1 | grep -E "error|OK$" | head -1 | sed 's/^error [0-9]* at [0-9]* depth lookup: //')
  meta=$(openssl x509 -in "$c" -noout -text | grep -E "Public-Key:|Signature Algorithm" | head -2 | tr -s ' ' | tr '\n' ' ')
  printf '%-22s %-60s %s\n' "${c%.pem}" "${res:0:60}" "$meta"
done
