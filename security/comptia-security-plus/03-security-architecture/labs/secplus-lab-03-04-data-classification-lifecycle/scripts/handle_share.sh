#!/usr/bin/env bash
# Security+ lab 03-04: apply handling rules after classification.
#   restricted files -> encrypted with age into <share>-encrypted/, plaintext securely deleted
#   retention expired -> securely deleted (disposal) with a disposal record
#   everything handled is logged to handling.log (who, when, what, sha256 before action)
# Usage: bash handle_share.sh <policy.yaml> <share-dir> <age-recipient-file>
set -euo pipefail
POLICY=$1 SHARE=$2 RCPT=$3
ENC="${SHARE%/}-encrypted"; LOG="${SHARE%/}-handling.log"
HERE=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$ENC"
log() { printf '%s %s %s %s\n' "$(date -u +%FT%TZ)" "${SUDO_USER:-$(id -un)}" "$1" "$2" >>"$LOG"; echo "$1 $2"; }

python3 "$HERE/classify_share.py" "$POLICY" "$SHARE" | while read -r file _type class rest; do
  [[ -f "$SHARE/$file" ]] || continue
  sum=$(sha256sum "$SHARE/$file" | cut -c1-16)
  if [[ $rest == *"-> dispose"* ]]; then
    shred -u "$SHARE/$file"; log DISPOSED "$file sha256:$sum"
  elif [[ $class == restricted ]]; then
    mkdir -p "$ENC/$(dirname "$file")"
    age -R "$RCPT" -o "$ENC/$file.age" "$SHARE/$file"
    shred -u "$SHARE/$file"; log ENCRYPTED "$file -> ${ENC##*/}/$file.age sha256:$sum"
  fi
done
