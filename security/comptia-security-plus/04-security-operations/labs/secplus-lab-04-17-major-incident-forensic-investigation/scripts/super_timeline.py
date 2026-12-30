#!/usr/bin/env python3
"""Lab 04-17: merge file-system, web, auth, firewall, IDS and volatile-process evidence into one UTC timeline.

  super_timeline.py <evidence_dir>      (expects web01.img and the files written by make_evidence.py)
"""
import csv
import json
import os
import re
import subprocess
import sys
from datetime import datetime

HERE = os.path.dirname(os.path.abspath(__file__))
YEAR = 2026


def syslog_ts(line):
    return datetime.strptime(f"{YEAR} {line[:15]}", "%Y %b %d %H:%M:%S")


def main():
    ev = sys.argv[1]
    rows = []
    out = subprocess.run([sys.executable, os.path.join(HERE, "fs_timeline.py"), os.path.join(ev, "web01.img"),
                          "--since", "2026-12-27T00:00"], capture_output=True, text=True, check=True).stdout
    for line in out.splitlines()[1:]:
        rows.append((datetime.strptime(line[:19], "%Y-%m-%d %H:%M:%S"), "file-mtime", line.split()[-1]))
    for line in open(os.path.join(ev, "web01-root/var/log/nginx/access.log"), encoding="utf-8"):
        m = re.match(r'(\S+) .*?\[(.+?) \+0000\] "(.+?)" (\d+)', line)
        rows.append((datetime.strptime(m.group(2), "%d/%b/%Y:%H:%M:%S"), "web", f"{m.group(1)} {m.group(3)} -> {m.group(4)}"))
    for name, src in (("web01-root/var/log/auth.log", "auth"), ("fw.log", "firewall")):
        for line in open(os.path.join(ev, name), encoding="utf-8"):
            rows.append((syslog_ts(line), src, line[16:].strip()))
    for line in open(os.path.join(ev, "ids-alerts.jsonl"), encoding="utf-8"):
        a = json.loads(line)
        rows.append((datetime.fromisoformat(a["ts"].rstrip("Z")), "ids", f"{a['msg']} {a['src']} -> {a['dst']}"))
    for p in csv.DictReader(open(os.path.join(ev, "volatile-pslist.csv"), encoding="utf-8")):
        rows.append((datetime.fromisoformat(p["start_utc"].rstrip("Z")), "process", f"pid {p['pid']} {p['user']}: {p['cmdline']}"))
    for t, src, text in sorted(rows):
        if t >= datetime(2026, 12, 27):
            print(f"{t:%m-%d %H:%M:%S}  {src:10} {text[:110]}")


if __name__ == "__main__":
    main()
