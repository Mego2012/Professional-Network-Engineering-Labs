#!/usr/bin/env bash
# Security+ lab 03-05: simulate a week of changes to a file server and back it up
# Mon full, Tue-Thu incremental (or differential with KIND=diff), encrypted to the backup key.
# Usage: KIND=incr|diff bash demo_week.sh <workdir>
set -euo pipefail
W=${1:?workdir}; KIND=${KIND:-incr}
HERE=$(cd "$(dirname "$0")" && pwd); B="python3 $HERE/backup_lab.py"
rm -rf "$W/src" "$W/repo-$KIND"; mkdir -p "$W/src/finance" "$W/src/hr" "$W/keys"
[[ -f $W/keys/backup.key ]] || { age-keygen -o "$W/keys/backup.key" 2>/dev/null; age-keygen -y "$W/keys/backup.key" > "$W/keys/backup.pub"; }
for i in $(seq 1 20); do head -c 20000 /dev/urandom > "$W/src/finance/ledger-$i.dat"; done
echo "policy v1" > "$W/src/hr/handbook.txt"
$B backup "$W/src" "$W/repo-$KIND" full --encrypt "$W/keys/backup.pub"         # Monday
for day in Tue Wed Thu; do
  sleep 1
  head -c 20000 /dev/urandom > "$W/src/finance/ledger-$day.dat"                # a new file per day
  echo "edit $day" >> "$W/src/hr/handbook.txt"                                  # and one change
  $B backup "$W/src" "$W/repo-$KIND" "$KIND" --encrypt "$W/keys/backup.pub"
done
$B list "$W/repo-$KIND"
