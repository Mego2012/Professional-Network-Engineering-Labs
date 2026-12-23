#!/usr/bin/env python3
"""Build one UTC super-timeline from the synthetic evidence of lab 05-06.

Sources (by file name in --evidence):
  fw01.log            ISO 8601 UTC ('Z')
  web01-access.log    nginx combined format, local time WITH offset (e.g. -0500)
  app01-auth.log      syslog 'Mon DD HH:MM:SS' - NO year, NO zone: supply --auth-tz and --year
  fs01-security.csv   Windows events exported with a UTC column
  soc-ticket.txt      not parsed (context only), but hash-verified

Each row gets: UTC time, source:line reference, host, summary and an ATT&CK hint from simple
keyword rules (a hint for the analyst - not an automatic verdict).

Usage:
    build_timeline.py --evidence ../data/evidence --auth-tz +01:00 --year 2026 --verify SHA256SUMS \
        --out timeline.csv [--ip 10.0.121.40]
"""
from __future__ import annotations

import argparse
import csv
import hashlib
import re
import sys
from datetime import datetime, timedelta, timezone
from pathlib import Path

HINTS = [  # (regex on the summary, technique)
    (r"POST /upload\.php", "T1190 Exploit Public-Facing Application / T1505.003 Web Shell"),
    (r"/uploads/cmd\.php\?c=id", "T1505.003 Web Shell; T1059.004 Unix Shell"),
    (r"\.env", "T1552.001 Unsecured Credentials: Credentials In Files"),
    (r"Failed password", "T1110 Brute Force (or mistyped stolen password)"),
    (r"Accepted password", "T1078 Valid Accounts; T1021.004 Remote Services: SSH"),
    (r"smbclient|EventID=5140|Logon type 3", "T1021.002 Remote Services: SMB/Windows Admin Shares"),
    (r"EventID=4663", "T1039 Data from Network Shared Drive"),
    (r"curl -s -T|bytes=7\d{8}", "T1048 Exfiltration Over Alternative Protocol / T1567"),
    (r"EventID=1102", "T1070.001 Indicator Removal: Clear Windows Event Logs"),
    (r"useradd|new user", "T1136.001 Create Account: Local Account"),
    (r"usermod -aG sudo", "T1098 Account Manipulation"),
    (r"lab-scanner|action=deny", "T1595 Active Scanning"),
]


def hint(text: str) -> str:
    return "; ".join(t for rx, t in HINTS if re.search(rx, text))


def parse_tz(value: str) -> timezone:
    m = re.fullmatch(r"([+-])(\d{2}):?(\d{2})", value)
    if not m:
        raise SystemExit(f"bad --auth-tz {value!r}; use +01:00 style")
    delta = timedelta(hours=int(m.group(2)), minutes=int(m.group(3)))
    return timezone(delta if m.group(1) == "+" else -delta)


def rows_fw(path: Path):
    for n, line in enumerate(path.read_text().splitlines(), 1):
        ts, host, rest = line.split(" ", 2)
        yield datetime.fromisoformat(ts.replace("Z", "+00:00")), f"{path.name}:{n}", host, rest


def rows_web(path: Path):
    rx = re.compile(r'^(\S+) \S+ \S+ \[([^\]]+)\] "([^"]*)" (\d{3}) (\d+) "[^"]*" "([^"]*)"')
    for n, line in enumerate(path.read_text().splitlines(), 1):
        m = rx.match(line)
        if not m:
            continue
        ts = datetime.strptime(m.group(2), "%d/%b/%Y:%H:%M:%S %z")
        yield ts, f"{path.name}:{n}", "web01", f"src={m.group(1)} \"{m.group(3)}\" {m.group(4)} ua=\"{m.group(6)}\""


def rows_auth(path: Path, tz: timezone, year: int):
    for n, line in enumerate(path.read_text().splitlines(), 1):
        stamp, host, msg = line[:15], line[16:].split(" ", 1)[0], line[16:].split(" ", 1)[1]
        ts = datetime.strptime(f"{year} {stamp}", "%Y %b %d %H:%M:%S").replace(tzinfo=tz)
        yield ts, f"{path.name}:{n}", host, msg


def rows_win(path: Path):
    with path.open(newline="") as fh:
        for n, r in enumerate(csv.DictReader(fh), 2):
            ts = datetime.fromisoformat(r["TimeCreatedUtc"].replace("Z", "+00:00"))
            lt = f" Logon type {r['LogonType']}" if r["LogonType"] else ""
            src = f" from {r['SourceIp']}" if r["SourceIp"] else ""
            yield ts, f"{path.name}:{n}", r["Computer"].lower(), f"EventID={r['EventID']} {r['Account']}{lt}{src}: {r['Detail']}"


def verify(evidence: Path, sums: str) -> bool:
    ok = True
    for line in (evidence / sums).read_text().splitlines():
        digest, name = line.split(maxsplit=1)
        actual = hashlib.sha256((evidence / name.lstrip("*")).read_bytes()).hexdigest()
        status = "OK" if actual == digest else "MISMATCH"
        ok &= actual == digest
        print(f"[hash] {name}: {status}")
    return ok


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--evidence", required=True)
    ap.add_argument("--auth-tz", default="+00:00", help="UTC offset of app01's clock (default +00:00 - check the ticket!)")
    ap.add_argument("--year", type=int, required=True)
    ap.add_argument("--verify", help="SHA256SUMS file name inside --evidence")
    ap.add_argument("--ip", help="only rows mentioning this IP or host")
    ap.add_argument("--out", help="write CSV here")
    args = ap.parse_args(argv)
    ev = Path(args.evidence)
    if args.verify and not verify(ev, args.verify):
        print("STOP: evidence integrity check failed - record it in the custody log and get a verified copy", file=sys.stderr)
        return 2
    rows = [*rows_fw(ev / "fw01.log"), *rows_web(ev / "web01-access.log"),
            *rows_auth(ev / "app01-auth.log", parse_tz(args.auth_tz), args.year), *rows_win(ev / "fs01-security.csv")]
    rows = [(t.astimezone(timezone.utc), ref, host, msg) for t, ref, host, msg in rows]
    if args.ip:
        rows = [r for r in rows if args.ip in r[3] or args.ip == r[2]]
    rows.sort(key=lambda r: (r[0], r[1]))
    writer = csv.writer(open(args.out, "w", newline="") if args.out else sys.stdout)  # noqa: SIM115
    writer.writerow(["utc", "source", "host", "event", "attack_hint"])
    for t, ref, host, msg in rows:
        writer.writerow([t.strftime("%Y-%m-%dT%H:%M:%SZ"), ref, host, msg, hint(msg)])
    if args.out:
        print(f"{len(rows)} events written to {args.out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
