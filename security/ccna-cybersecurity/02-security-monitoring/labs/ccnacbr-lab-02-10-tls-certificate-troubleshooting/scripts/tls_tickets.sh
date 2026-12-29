#!/usr/bin/env bash
# Lab 02-10: start five local TLS servers (127.0.0.1:9441-9445), each with one configuration ticket,
# and connect to each with a client the way the ticket describes. Requires the cases built by make_cert_cases.py.
# Usage: bash tls_tickets.sh ./cases
set -uo pipefail
cd "${1:-./cases}" || exit 1
pids=()
start() { openssl s_server -accept "127.0.0.1:$1" -www -quiet "${@:2}" >/dev/null 2>&1 & pids+=($!); }
trap 'kill "${pids[@]}" 2>/dev/null' EXIT

start 9441 -cert case01-good.pem -key case01-good.key -cert_chain issuing.pem
start 9442 -cert case08-nochain.pem -key case08-nochain.key
start 9443 -cert case01-good.pem -key case01-good.key -cert_chain issuing.pem -tls1_3
start 9444 -cert case01-good.pem -key case01-good.key -cert_chain issuing.pem -no_tls1_3 -cipher AES256-GCM-SHA384
start 9445 -cert case04-wrongname.pem -key case04-wrongname.key -cert_chain issuing.pem
sleep 1

probe() {  # port, label, extra client options...
  local out
  out=$(echo | timeout 10 openssl s_client -connect "127.0.0.1:$1" -servername web1.corp.example.com \
        -verify_hostname web1.corp.example.com -CAfile root.pem -verify_return_error -brief "${@:3}" 2>&1)
  printf '%-44s ' "T$(( $1 - 9440 )) $2"
  echo "$out" | grep -oE "Protocol version: \S+|Ciphersuite: \S+|verify error:num=[0-9]+:[a-z ]+|(sslv3|tlsv1[0-9]*) alert [a-z ]+" \
    | sort -u | tr '\n' ';'
  echo
}
probe 9441 "baseline (default client)"
probe 9442 "users report 'untrusted' errors"
probe 9443 "legacy app limited to TLS 1.2" -tls1_2
probe 9444 "hardened client: ECDHE suites only" -tls1_2 -cipher 'ECDHE+AESGCM'
probe 9445 "new server, old name"
