#!/usr/bin/env bash
# Security+ lab 03-15: create the "nightly backup" set found at the DR site, with its manifest, then damage it the
# way the exercise injects: one file silently corrupted, one missing.
# Usage: bash make_backup_set.sh <dir>
set -euo pipefail
D=${1:?dir}; rm -rf "$D"; mkdir -p "$D"; cd "$D"
for t in customers orders payments inventory; do
  python3 -c "import random,sys; r=random.Random('$t'); sys.stdout.write(''.join(f'{r.randint(1,10**9)},$t\n' for _ in range(5000)))" > "db-$t.csv"
done
sha256sum db-*.csv > SHA256SUMS
printf 'X' | dd of=db-orders.csv bs=1 seek=1000 conv=notrunc status=none     # bit rot / partial write
rm db-inventory.csv                                                          # job silently skipped a table
ls -l
