#!/usr/bin/env python3
"""Data handling checks for Security+ lab 03-10: DLP filtering of outgoing mail and geofencing of data access.

  handling_check.py dlp <handling.yaml> <outbox-dir>
  handling_check.py geo <handling.yaml> <access-log.csv>
"""
from __future__ import annotations

import csv
import fnmatch
import re
import sys
from pathlib import Path

import yaml


def luhn(num: str) -> bool:
    ds = [int(c) for c in num if c.isdigit()][::-1]
    return sum(d if i % 2 == 0 else (d * 2 - 9 if d * 2 > 9 else d * 2) for i, d in enumerate(ds)) % 10 == 0


def internal(addr: str, domains: list[str]) -> bool:
    dom = addr.rsplit("@", 1)[-1].strip().lower()
    return any(fnmatch.fnmatch(dom, d) for d in domains)


def dlp(cfg: dict, outbox: Path) -> int:
    rules = cfg["dlp"]
    flags = 0 if rules["marking_case_sensitive"] else re.I
    blocked = 0
    for f in sorted(outbox.glob("*.eml")):
        head, _, body = f.read_text(encoding="utf-8").partition("\n\n")
        to = re.search(r"^To:\s*(\S+)", head, re.M).group(1)
        ext = not internal(to, cfg["internal_domains"])
        reasons = []
        if ext:
            if any(luhn(m.group()) for m in re.finditer(rules["card_pattern"], body)):
                reasons.append("card number")
            if re.search(rules["marking_pattern"], head + body, flags):
                reasons.append("classification marking")
            if len(re.findall(r"[\w.+-]+@[\w-]+\.[\w.]+", body)) > rules["max_emails_external"]:
                reasons.append("bulk personal data")
        verdict = "BLOCK" if reasons else "ALLOW"
        blocked += bool(reasons)
        print(f"{verdict:<5} {f.name:<30} to {to:<30} {'external' if ext else 'internal'}  {', '.join(reasons)}")
    print(f"{blocked} message(s) blocked")
    return 0


def geo(cfg: dict, log: Path) -> int:
    g = cfg["geofence"]
    for r in csv.DictReader(open(log, encoding="utf-8")):
        country = r["vpn_exit_country"] if (g["trust_vpn_exit_country"] and r["vpn_exit_country"]) else r["device_country"]
        if r["classification"] == "restricted":
            ok = country in g["restricted_data_countries"]
        else:
            ok = True
        print(f"{'ALLOW' if ok else 'DENY ':<5} {r['time']} {r['user']:<6} device {r['device_country']} "
              f"vpn {r['vpn_exit_country'] or '-':<2} {r['dataset']} ({r['classification']}) decided on {country}")
    return 0


def main(argv: list[str]) -> int:
    if len(argv) != 3 or argv[0] not in ("dlp", "geo"):
        print(__doc__)
        return 2
    cfg = yaml.safe_load(open(argv[1], encoding="utf-8"))
    return dlp(cfg, Path(argv[2])) if argv[0] == "dlp" else geo(cfg, Path(argv[2]))


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
