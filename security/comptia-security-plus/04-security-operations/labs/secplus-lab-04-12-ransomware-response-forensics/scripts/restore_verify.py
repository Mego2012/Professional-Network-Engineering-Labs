#!/usr/bin/env python3
"""Lab 04-12: decide what to restore — compare the live share with the last clean backup manifest.

  restore_verify.py <share_dir> <backup_dir>     (backup_dir contains MANIFEST.sha256)
"""
import hashlib
import os
import sys


def main():
    share, backup = sys.argv[1], sys.argv[2]
    man = {}
    for line in open(os.path.join(backup, "MANIFEST.sha256"), encoding="utf-8"):
        d, n = line.rstrip("\n").split("  ", 1)
        man[n] = d
    restore = ok = 0
    for name, digest in sorted(man.items()):
        b = os.path.join(backup, name)
        if hashlib.sha256(open(b, "rb").read()).hexdigest() != digest:
            print(f"BACKUP CORRUPT  {name} - do not restore from this set")
            continue
        live = os.path.join(share, name)
        if os.path.exists(live) and hashlib.sha256(open(live, "rb").read()).hexdigest() == digest:
            ok += 1
        else:
            restore += 1
            print(f"RESTORE         {name}{' (live copy missing; .locked present)' if os.path.exists(live + '.locked') else ''}")
    print(f"{ok} intact, {restore} to restore from backup set {os.path.basename(os.path.normpath(backup))}")


if __name__ == "__main__":
    main()
