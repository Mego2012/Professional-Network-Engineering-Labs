#!/usr/bin/env bash
# Send a RADIUS Change-of-Authorization (CoA) "reauthenticate" for one switch session, from RAD1.
#   ./coa-reauth.sh <audit-session-id from "show authentication sessions interface Gi0/1 details">
# The CoA secret is read from the terminal, never from the command line.
set -euo pipefail
sid="${1:?audit session id}"
nas="${NAS:-10.0.99.2}"
read -rsp "CoA shared secret for ${nas}: " coasecret; echo
printf 'Cisco-AVPair = "audit-session-id=%s"\nCisco-AVPair += "subscriber:command=reauthenticate"\n' "${sid}" \
  | radclient -x "${nas}:1700" coa "${coasecret}"
