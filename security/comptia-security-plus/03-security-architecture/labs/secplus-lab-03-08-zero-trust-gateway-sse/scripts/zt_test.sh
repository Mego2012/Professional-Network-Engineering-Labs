#!/usr/bin/env bash
# Security+ lab 03-08: request matrix against the gateway (user x device x app).
# Usage: ZT_SIGNING_KEY=... bash zt_test.sh <pki-dir> [port]
set -euo pipefail
PKI=${1:?pki dir}; PORT=${2:-8443}; HERE=$(cd "$(dirname "$0")" && pwd)
tok() { python3 "$HERE/idp.py" issue "$@"; }
req() { # label app device token
  local args=(-s -o /dev/null -w '%{http_code}' --cacert "$PKI/gateway.crt" -m 3)
  [[ $3 != none ]] && args+=(--cert "$PKI/$3.crt" --key "$PKI/$3.key")
  [[ -n $4 ]] && args+=(-H "Authorization: Bearer $4")
  local code; code=$(curl "${args[@]}" "https://127.0.0.1:$PORT/$2" || true)
  [[ $code == 000 ]] && code="000 (TLS handshake rejected)"
  printf '%-44s %s\n' "$1" "$code"
}
A_MFA=$(tok amira --mfa); A_NOMFA=$(tok amira); J=$(tok jonas); L_MFA=$(tok lena --mfa); OLD=$(tok amira --mfa --age-minutes 120)
req "1 amira+MFA  LT-0142 compliant  payroll"   payroll LT-0142  "$A_MFA"
req "2 amira no MFA LT-0142          payroll"   payroll LT-0142  "$A_NOMFA"
req "3 jonas      LT-0199 unmanaged  wiki"      wiki    LT-0199  "$J"
req "4 jonas      LT-0199            payroll"   payroll LT-0199  "$J"
req "5 lena+MFA   LT-0150 unpatched  admin"     admin   LT-0150  "$L_MFA"
req "6 lena+MFA   LT-0160 stale posture admin"  admin   LT-0160  "$L_MFA"
req "7 amira+MFA  PHONE-07 not in inventory wiki" wiki  PHONE-07 "$A_MFA"
req "8 amira+MFA  no client certificate wiki"   wiki    none     "$A_MFA"
req "9 amira+MFA  token 2 h old      payroll"   payroll LT-0142  "$OLD"
req "10 amira+MFA rogue cert (untrusted CA)"    wiki    rogue    "$A_MFA"
req "11 forged token (signature changed)"       payroll LT-0142  "${A_MFA%?}x"
