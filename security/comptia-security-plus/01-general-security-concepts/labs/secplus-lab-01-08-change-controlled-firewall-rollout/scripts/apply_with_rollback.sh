#!/usr/bin/env bash
# Security+ lab 01-08: apply an nftables ruleset with an automatic backout ("commit confirmed").
# Usage: sudo bash apply_with_rollback.sh <new-ruleset.nft> [seconds]
# 1. syntax check  2. save the running ruleset  3. apply  4. wait for "confirm" from a NEW session
# 5. no confirmation within the timeout -> restore the saved ruleset (you may have locked yourself out).
set -euo pipefail
NEW=${1:?ruleset file}
TIMEOUT=${2:-120}
[[ $EUID -eq 0 ]] || { echo "run as root" >&2; exit 1; }
STAMP=$(date +%Y%m%d-%H%M%S)
BACKUP=/var/backups/nft-pre-$STAMP.nft
FLAG=/run/nft-confirm

nft -c -f "$NEW"                                   # never load a file that does not parse
mkdir -p /var/backups
{ echo "flush ruleset"; nft list ruleset; } > "$BACKUP"
rm -f "$FLAG"
logger -t rfc-change "applying $NEW, backup $BACKUP, auto-rollback in ${TIMEOUT}s"
nft -f <(echo "flush ruleset"; cat "$NEW")
echo "Applied. From a NEW SSH session run:  sudo touch $FLAG   (within ${TIMEOUT}s)"
for _ in $(seq "$TIMEOUT"); do
  if [[ -e $FLAG ]]; then
    logger -t rfc-change "confirmed $NEW"
    echo "Confirmed - keeping the new ruleset. Backup: $BACKUP"
    exit 0
  fi
  sleep 1
done
nft -f "$BACKUP"
logger -t rfc-change "NOT confirmed - rolled back to $BACKUP"
echo "No confirmation - rolled back to $BACKUP" >&2
exit 1
