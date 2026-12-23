#!/usr/bin/env bash
# Minimal private CA for encor-lab-14-08 (OpenSSL 3). Lab use only: keys are unencrypted.
#
#   ./lab_ca.sh init                       create the root CA in ./lab-ca
#   ./lab_ca.sh server <dns-name>          key + certificate with serverAuth EKU and SAN
#   ./lab_ca.sh client <cn>                key + certificate with clientAuth EKU
#   ./lab_ca.sh sign-csr <file.csr> <dns>  sign a CSR made elsewhere (e.g. by IOS XE) as a server cert
#   ./lab_ca.sh expired-client <cn>        client certificate that expired yesterday (troubleshooting)
#   ./lab_ca.sh revoke <cert.pem>          revoke a certificate and regenerate the CRL
#   ./lab_ca.sh crl                        regenerate crl.pem (valid 7 days)
set -euo pipefail

CA_DIR="${CA_DIR:-$PWD/lab-ca}"
CNF="$CA_DIR/openssl.cnf"

write_cnf() {
  cat >"$CNF" <<EOF
[ ca ]
default_ca = lab_ca
[ lab_ca ]
dir               = $CA_DIR
database          = \$dir/index.txt
serial            = \$dir/serial
crlnumber         = \$dir/crlnumber
new_certs_dir     = \$dir/newcerts
certificate       = \$dir/ca.pem
private_key       = \$dir/private/ca.key
default_md        = sha256
default_days      = 365
default_crl_days  = 7
policy            = policy_any
copy_extensions   = none
unique_subject    = no
[ policy_any ]
commonName        = supplied
organizationName  = optional
countryName       = optional
[ req ]
distinguished_name = dn
prompt            = no
[ dn ]
CN = Lab Root CA
[ v3_ca ]
basicConstraints  = critical, CA:true
keyUsage          = critical, keyCertSign, cRLSign
subjectKeyIdentifier = hash
[ server_ext ]
basicConstraints  = CA:false
keyUsage          = critical, digitalSignature, keyEncipherment
extendedKeyUsage  = serverAuth
subjectAltName    = DNS:\${ENV::SAN_DNS}
[ client_ext ]
basicConstraints  = CA:false
keyUsage          = critical, digitalSignature
extendedKeyUsage  = clientAuth
EOF
}

sign() {  # $1 csr  $2 out  $3 extension section  [$4.. extra openssl ca options]
  local csr="$1" out="$2" ext="$3"
  shift 3
  openssl ca -batch -config "$CNF" -extensions "$ext" -in "$csr" -out "$out" -notext "$@"
}

cmd="${1:-}"
case "$cmd" in
  init)
    mkdir -p "$CA_DIR"/{private,newcerts,issued}
    chmod 700 "$CA_DIR/private"
    : >"$CA_DIR/index.txt"
    echo 1000 >"$CA_DIR/serial"
    echo 1000 >"$CA_DIR/crlnumber"
    export SAN_DNS=unused
    write_cnf
    openssl req -x509 -new -newkey rsa:3072 -nodes -days 730 -config "$CNF" -extensions v3_ca \
      -keyout "$CA_DIR/private/ca.key" -out "$CA_DIR/ca.pem"
    "$0" crl
    echo "CA ready: $CA_DIR/ca.pem"
    ;;
  server)
    name="${2:?dns name}"
    export SAN_DNS="$name"
    openssl req -new -newkey rsa:2048 -nodes -subj "/CN=$name" \
      -keyout "$CA_DIR/issued/$name.key" -out "$CA_DIR/issued/$name.csr"
    sign "$CA_DIR/issued/$name.csr" "$CA_DIR/issued/$name.pem" server_ext
    ;;
  client)
    cn="${2:?common name}"
    export SAN_DNS=unused
    openssl req -new -newkey rsa:2048 -nodes -subj "/CN=$cn" \
      -keyout "$CA_DIR/issued/$cn.key" -out "$CA_DIR/issued/$cn.csr"
    sign "$CA_DIR/issued/$cn.csr" "$CA_DIR/issued/$cn.pem" client_ext
    ;;
  expired-client)
    cn="${2:?common name}"
    export SAN_DNS=unused
    openssl req -new -newkey rsa:2048 -nodes -subj "/CN=$cn" \
      -keyout "$CA_DIR/issued/$cn.key" -out "$CA_DIR/issued/$cn.csr"
    start=$(date -u -d '-30 days' +%Y%m%d%H%M%SZ)
    end=$(date -u -d '-1 day' +%Y%m%d%H%M%SZ)
    sign "$CA_DIR/issued/$cn.csr" "$CA_DIR/issued/$cn.pem" client_ext -startdate "$start" -enddate "$end"
    ;;
  sign-csr)
    csr="${2:?csr file}"
    export SAN_DNS="${3:?dns name}"
    sign "$csr" "$CA_DIR/issued/$SAN_DNS.pem" server_ext
    ;;
  revoke)
    export SAN_DNS=unused
    openssl ca -config "$CNF" -revoke "${2:?certificate}"
    "$0" crl
    ;;
  crl)
    export SAN_DNS=unused
    openssl ca -config "$CNF" -gencrl -out "$CA_DIR/crl.pem"
    echo "CRL written: $CA_DIR/crl.pem"
    ;;
  *)
    sed -n '2,11p' "$0"
    exit 1
    ;;
esac
