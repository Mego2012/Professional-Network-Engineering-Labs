#!/usr/bin/env bash
# Lab 01-09 - policy tests against RAD01 without touching R1 (run on ADMIN-PC, package freeradius-utils).
# The shared secret and the lab password are read from the terminal, never stored in this file.
set -euo pipefail
server="${1:-10.0.99.20}"
read -r -s -p "RADIUS shared secret: " secret; echo
read -r -s -p "Lab user password: " pw; echo
t() {  # t <description> <user> <nas-ip> <calling-station-id>
  local desc="$1" user="$2" nas="$3" csid="$4" out
  out=$(printf 'User-Name = "%s"\nUser-Password = "%s"\nNAS-IP-Address = %s\nCalling-Station-Id = "%s"\nService-Type = Login-User\n' \
        "$user" "$pw" "$nas" "$csid" | radclient -x -r 1 -t 3 "$server:1812" auth "$secret" 2>&1 || true)
  code=$(grep -oE '^Received Access-(Accept|Reject)' <<<"$out" | cut -d' ' -f2 || true)
  reply=$(grep -oE '(Cisco-AVPair|Reply-Message) = "[^"]*"' <<<"$out" | tr '\n' ' ' || true)
  printf '%-34s %-14s %s\n' "$desc" "${code:-NO-ANSWER}" "$reply"
}
t "T1 nina from ADMIN-PC to R1"           nina   10.0.99.1 10.0.99.10
t "T2 hank from ADMIN-PC to R1"           hank   10.0.99.1 10.0.99.10
t "T3 audrey from ADMIN-PC to R1"         audrey 10.0.99.1 10.0.99.10
t "T4 audrey from a user PC to R1"        audrey 10.0.99.1 10.0.10.10
t "T5 audrey to another NAS"              audrey 10.0.99.2 10.0.99.10
t "T6 oldeng (leaver)"                    oldeng 10.0.99.1 10.0.99.10
