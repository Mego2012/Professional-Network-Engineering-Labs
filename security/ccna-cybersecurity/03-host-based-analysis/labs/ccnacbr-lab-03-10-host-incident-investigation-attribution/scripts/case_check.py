#!/usr/bin/env python3
"""Investigation helper for case IR-2026-131 (lab 03-10).

  custody   re-hash every evidence file and compare with custody.csv; flag missing transfer records
  timeline  merge nginx (offset configurable), auth.log (UTC) and auditd (epoch) into one UTC timeline
  sandbox   compare the sandbox report's target hash with the collected binary
Usage: python3 case_check.py CASE_DIR custody|timeline|sandbox [--nginx-offset +04:00]
"""
from __future__ import annotations

import argparse
import csv
import hashlib
import json
import re
from datetime import datetime, timedelta, timezone
from pathlib import Path
from urllib.parse import unquote


def custody(c: Path) -> None:
    for r in csv.DictReader(open(c / "custody.csv")):
        cur = hashlib.sha256((c / "evidence" / r["file"]).read_bytes()).hexdigest()
        state = "OK      " if cur == r["sha256"] else "MISMATCH"
        gap = "" if r["transfers"] else "  (no transfer recorded - who has held it since intake?)"
        print(f"{state} {r['item']} {r['file']:24} register={r['sha256'][:12]}... file={cur[:12]}...{gap}")


def timeline(c: Path, offset: str) -> None:
    sign = 1 if offset[0] == "+" else -1
    hh, mm = map(int, offset[1:].split(":"))
    rows = []
    for line in (c / "evidence/E01-nginx-access.log").read_text().splitlines():
        m = re.match(r'(\S+) .*?\[(\S+) [+-]\d{4}\] "(\S+) (\S+)', line)
        local = datetime.strptime(m[2], "%d/%b/%Y:%H:%M:%S")
        t = (local - sign * timedelta(hours=hh, minutes=mm)).replace(tzinfo=timezone.utc)
        rows.append((t, "nginx", f"{m[1]} {m[3]} {unquote(m[4])[:90]}"))
    for line in (c / "evidence/E02-auth.log").read_text().splitlines():
        t = datetime.strptime("2026 " + line[:15], "%Y %b %d %H:%M:%S").replace(tzinfo=timezone.utc)
        rows.append((t, "auth", line[16:].split(": ", 1)[1][:100]))
    execs: dict[str, str] = {}
    for line in (c / "evidence/E03-audit.log").read_text().splitlines():
        m = re.search(r"audit\((\d+)\.\d+:(\d+)\)", line)
        if line.startswith("type=EXECVE"):
            args = " ".join(a for _, a in re.findall(r'a(\d+)="([^"]*)"', line))
            execs[m[2]] = args
            rows.append((datetime.fromtimestamp(int(m[1]), timezone.utc), "auditd", f"execve uid=33: {args}"))
        elif line.startswith("type=SOCKADDR"):
            hexa = re.search(r"saddr=(\w+)", line)[1]
            port, ip = int(hexa[4:8], 16), ".".join(str(int(hexa[i:i + 2], 16)) for i in range(8, 16, 2))
            rows.append((datetime.fromtimestamp(int(m[1]), timezone.utc), "auditd", f"connect -> {ip}:{port}"))
    for t, src, what in sorted(rows):
        print(f"{t:%Y-%m-%d %H:%M:%S}Z {src:6} {what}")


def sandbox(c: Path) -> None:
    rep = json.loads((c / "sandbox-report.json").read_text())
    have = hashlib.sha256((c / "evidence/E04-kthreadd2.bin").read_bytes()).hexdigest()
    same = rep["target"]["sha256"] == have
    print(f"report target  {rep['target']['sha256']}  ({rep['verdict']['family_guess']})")
    print(f"collected E04  {have}")
    print("SAME FILE" if same else "DIFFERENT FILE - the report describes another sample; behaviour may differ")


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("case", type=Path)
    ap.add_argument("view", choices=["custody", "timeline", "sandbox"])
    ap.add_argument("--nginx-offset", default="+00:00", help="UTC offset of the nginx log timestamps' local time (default assumes UTC)")
    a = ap.parse_args()
    {"custody": lambda: custody(a.case), "timeline": lambda: timeline(a.case, a.nginx_offset), "sandbox": lambda: sandbox(a.case)}[a.view]()


if __name__ == "__main__":
    main()
