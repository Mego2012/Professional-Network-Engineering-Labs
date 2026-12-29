#!/usr/bin/env bash
# Send a RADIUS Change-of-Authorization (CoA) "reauthenticate" for one switch session, from RAD1.
#   ./coa-reauth.sh <audit-session-id from "show authentication sessions interface Gi0/1 details">
# The CoA secret is read from the terminal and handed to radclient through a file
# descriptor (-S), so it never appears on a command line or in the process list.
set -euo pipefail
sid="${1:?audit session id}"
nas="${NAS:-10.0.99.2}"
read -rsp "CoA shared secret for ${nas}: " coasecret; echo
printf 'Cisco-AVPair = "audit-session-id=%s"\nCisco-AVPair += "subscriber:command=reauthenticate"\n' "${sid}" \
  | radclient -x -S <(printf '%s\n' "${coasecret}") "${nas}:1700" coa
unset coasecret
