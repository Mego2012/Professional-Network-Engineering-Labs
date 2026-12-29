#!/usr/bin/env python3
"""Merge the lab 02-06 evidence into one UTC timeline and re-attribute post-NAT flows to inside hosts.

Usage: python3 correlate.py CASEDIR [--fw-utc-offset HOURS] [--scale-sampled]

  --fw-utc-offset   hours to SUBTRACT from fw-nat.log times to get UTC (the firewall logs local time)
  --scale-sampled   multiply sampled NetFlow packet/byte counts by the sampling rate (an estimate!)

Without the options the timeline is deliberately wrong in the two ways the lab asks you to find.
"""
from __future__ import annotations

import argparse
import csv
import json
import re
from datetime import datetime, timedelta, timezone
from pathlib import Path

YEAR = 2026


def parse(case: Path, fw_offset: float, scale: bool) -> tuple[list, dict]:
    ev: list[tuple[datetime, str, str]] = []
    nat: dict[int, tuple[datetime, str]] = {}  # outside port -> (time, inside host:port)

    for line in (case / "email-gateway.log").read_text().splitlines():
        m = re.match(r"(\S+) mid=(\d+) from=<([^>]+)> to=<([^>]+)> subject=\"([^\"]+)\".*dmarc=(\w+).*action=(\S+)", line)
        if m:
            ev.append((datetime.fromisoformat(m[1].replace("Z", "+00:00")), "EMAIL",
                       f"{m[3]} -> {m[4]} '{m[5]}' dmarc={m[6]} action={m[7]}"))
    for line in (case / "proxy-access.log").read_text().splitlines():
        f = line.split()
        if len(f) >= 11:
            ev.append((datetime.fromtimestamp(float(f[0]), tz=timezone.utc), "PROXY",
                       f"{f[2]} user={f[7]} {f[3]} {f[5]} {f[6]} bytes={f[4]} cat={f[10]}"))
    for r in csv.DictReader(open(case / "ngfw-events.csv", encoding="utf-8")):
        ev.append((datetime.fromisoformat(r["time_utc"].replace("Z", "+00:00")), "NGFW",
                   f"{r['src_ip']} {r['user']} -> {r['dst_ip']}:{r['dst_port']} app={r['application']} "
                   f"file={r['file_name'] or '-'} verdict={r['file_verdict'] or '-'} out={r['bytes_out']} in={r['bytes_in']}"))
    for line in (case / "fw-nat.log").read_text().splitlines():
        if line.startswith("#"):
            ev.append((None, "FW", line))
            continue
        when = datetime.strptime(f"{YEAR} {line[:15]}", "%Y %b %d %H:%M:%S").replace(tzinfo=timezone.utc) - timedelta(hours=fw_offset)
        msg = line[20:]
        ev.append((when, "FW", msg))
        m = re.search(r"XLATE_CREATE: tcp (\S+) -> \S+:(\d+)", msg)
        if m:
            nat[int(m[2])] = (when, m[1])
    for r in csv.DictReader(open(case / "edge-flows.csv", encoding="utf-8")):
        rate = int(r["sampling"].split(":")[1]) if scale else 1
        port = int(r["sport"])
        inside = nat.get(port, (None, "UNKNOWN (no NAT record)"))[1]
        ev.append((datetime.fromisoformat(r["start_utc"].replace("Z", "+00:00")), "FLOW",
                   f"{r['src']}:{port} -> {r['dst']}:{r['dport']} pkts={int(r['packets']) * rate} bytes={int(r['bytes']) * rate}"
                   f"{' (scaled x' + str(rate) + ')' if scale else ''} inside={inside}"))
    for line in (case / "lb-access.log").read_text().splitlines():
        m = re.match(r"(\S+) lb1 haproxy: (\S+) \[\S+\] (\S+) (\d+) \"(\S+) (\S+).*xff=(\S+)", line)
        if m:
            ev.append((datetime.strptime(m[1], "%d/%b/%Y:%H:%M:%S").replace(tzinfo=timezone.utc), "LB",
                       f"peer={m[2]} xff={m[7]} -> {m[3]} {m[4]} {m[5]} {m[6][:60]}"))
    for line in (case / "eve-alerts.json").read_text().splitlines():
        a = json.loads(line)
        ev.append((datetime.strptime(a["timestamp"], "%Y-%m-%dT%H:%M:%S.%f%z"), "IDS",
                   f"{a['src_ip']} -> {a['dest_ip']}:{a['dest_port']} sid={a['alert']['signature_id']} '{a['alert']['signature']}'"))
    return ev, nat


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("case")
    ap.add_argument("--fw-utc-offset", type=float, default=0.0)
    ap.add_argument("--scale-sampled", action="store_true")
    a = ap.parse_args()
    ev, _ = parse(Path(a.case), a.fw_utc_offset, a.scale_sampled)
    gaps = [e for e in ev if e[0] is None]
    for when, src, text in sorted((e for e in ev if e[0] is not None), key=lambda e: e[0]):
        print(f"{when:%H:%M:%S}Z {src:5} {text}")
    for _, src, text in gaps:
        print(f"   NOTE {src}: {text}")


if __name__ == "__main__":
    main()
