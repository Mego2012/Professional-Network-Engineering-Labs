#!/usr/bin/env bash
# Lab 03-06: run the endpoint scanners with one configuration set against a fake endpoint tree.
# Usage: bash scan.sh CONFIG_DIR ENDPOINT_ROOT      (CONFIG_DIR = configs/initial or configs/final)
set -uo pipefail
CFG=$(readlink -f "$1"); ROOT=$(readlink -f "$2")
NAME="$(basename "$(dirname "$CFG")")/$(basename "$CFG")"
# shellcheck source=/dev/null
source "$CFG/scan.conf"          # defines CLAM_EXCLUDE (array of directory regexes)
args=()
for d in "${CLAM_EXCLUDE[@]}"; do args+=(--exclude-dir="$d"); done
echo "== ClamAV (custom DB $NAME/lab.hsb, excludes: ${CLAM_EXCLUDE[*]:-none})"
clamscan -r --infected --no-summary -d "$CFG/lab.hsb" "${args[@]}" "$ROOT" | sed "s#$ROOT/##"
echo "== YARA ($NAME/lab.yar)"
yara -r "$CFG/lab.yar" "$ROOT" 2>&1 | sed "s#$ROOT/##"
echo "== FIM (watched paths: $(grep -v '^#' "$CFG/fim-paths.txt" | tr '\n' ' '))"
python3 "$(dirname "$0")/fim.py" check "$ROOT" "$CFG/fim-paths.txt" "$ROOT.fimdb-$(basename "$CFG")"
