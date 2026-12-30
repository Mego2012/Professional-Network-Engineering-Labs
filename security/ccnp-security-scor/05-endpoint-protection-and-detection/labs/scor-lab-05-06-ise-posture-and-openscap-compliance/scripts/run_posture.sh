#!/usr/bin/env bash
# run_posture.sh - evaluate (and optionally remediate) the endpoint with OpenSCAP + SCAP Security Guide.
# Usage: sudo ./run_posture.sh <profile-id> [--remediate]
set -euo pipefail
DS=$(find /usr/share/xml/scap/ssg/content -name "ssg-ubuntu24*-ds.xml" 2>/dev/null | head -1)
[ -n "$DS" ] || { echo "SCAP Security Guide datastream for Ubuntu 24.04 not found (install ssg-debderived or build SSG)"; exit 1; }
PROFILE=${1:?profile id, list them with: oscap info $DS}
OUT=/var/tmp/posture-$(date +%Y%m%d-%H%M%S)
mkdir -p "$OUT"
ARGS=(xccdf eval --profile "$PROFILE" --results "$OUT/results.xml" --report "$OUT/report.html")
if [ "${2:-}" = "--remediate" ]; then ARGS+=(--remediate); fi
oscap "${ARGS[@]}" "$DS" || true      # oscap exits 2 when any rule fails; that is a result, not an error
python3 "$(dirname "$0")/summarize_xccdf.py" "$OUT/results.xml" --mandatory-file "$(dirname "$0")/../configs/mandatory-rules.txt"
