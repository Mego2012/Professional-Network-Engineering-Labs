#!/usr/bin/env python3
"""Normalise IDS, proxy, firewall, AV, NetFlow and Sysmon records into one UTC timeline (a tiny SIEM).

Usage:
    python3 normalize.py -d case/ -p ../configs/parsers.yaml                     # all events, time-ordered
    python3 normalize.py -d case/ -p ../configs/parsers.yaml --ip 10.0.20.40     # pivot on one address
    python3 normalize.py -d case/ -p ../configs/parsers.yaml --host PC-40        # pivot on a host name (Sysmon, AV)
    python3 normalize.py -d case/ -p ../configs/parsers.yaml --grep 'cdn-sync'   # regex over the rendered lines
    python3 normalize.py -d case/ -p ../configs/parsers.yaml --stats             # parsed/unparsed per source

Inputs in the case directory: eve.json (Suricata), proxy-access.log, fw1-kern.log, endpoint-av.log, flows.txt
(nfdump), sysmon.jsonl. Missing files are skipped. Requires PyYAML.
"""
from __future__ import annotations

import argparse
import calendar
import json
import pathlib
import re
import time

import yaml

MONTHS = {m: i for i, m in enumerate(calendar.month_abbr) if m}


def iso(epoch: float) -> str:
    return time.strftime("%Y-%m-%dT%H:%M:%S", time.gmtime(epoch)) + f".{int(round(epoch % 1, 3) * 1000):03d}Z"


def ev(epoch, tech, src_ip="", src_port="", dst_ip="", dst_port="", who="", what="", **extra):
    return {"epoch": epoch, "ts": iso(epoch), "tech": tech, "src_ip": src_ip, "src_port": str(src_port),
            "dst_ip": dst_ip, "dst_port": str(dst_port), "who": who, "what": what, **extra}


def parse_eve(path: pathlib.Path):
    for line in path.read_text().splitlines():
        e = json.loads(line)
        if e.get("event_type") not in ("alert", "http", "dns"):
            continue
        t = calendar.timegm(time.strptime(e["timestamp"][:19], "%Y-%m-%dT%H:%M:%S")) + float("0." + e["timestamp"][20:26])
        if e["event_type"] == "alert":
            what = f"[{e['alert']['signature_id']}] {e['alert']['signature']}"
            tech = "IDS/IPS (Suricata alert)"
        elif e["event_type"] == "http":
            h = e["http"]
            what = f"{h.get('http_method', '?')} {h.get('url', '')} UA={h.get('http_user_agent', '-')}"
            tech = "IDS/IPS (Suricata http log)"
        else:
            if e["dns"].get("type") != "query":
                continue
            what = f"DNS query {e['dns'].get('rrname')}"
            tech = "IDS/IPS (Suricata dns log)"
        yield ev(t, tech, e["src_ip"], e.get("src_port", ""), e["dest_ip"], e.get("dest_port", ""), "", what,
                 kind=e["event_type"])


def parse_regex(path: pathlib.Path, spec: dict, stats: dict):
    rx = re.compile(spec["regex"])
    name = spec["tech"]
    for line in path.read_text().splitlines():
        m = rx.search(line)
        if not m:
            stats[name][1] += 1
            continue
        stats[name][0] += 1
        g = m.groupdict()
        if "epoch" in g:
            t = float(g["epoch"])
        elif "iso" in g:
            t = calendar.timegm(time.strptime(g["iso"], "%Y-%m-%dT%H:%M:%SZ"))
        elif "mon" in g:
            local = time.strptime(f"{spec['year']} {MONTHS[g['mon']]} {g['day']} {g['hms']}", "%Y %m %d %H:%M:%S")
            t = calendar.timegm(local) - spec.get("utc_offset_hours", 0) * 3600
        else:
            t = calendar.timegm(time.strptime(g["ts"][:19], "%Y-%m-%d %H:%M:%S")) + float("0." + g["ts"][20:23])
        if "url" in g:
            what = f"{g['method']} {g['url']} -> {g['result']}/{g['status']} {g['bytes']} B"
        elif "threat" in g:
            what = f"{g['threat']} {g['file']} sha256={g['sha256'][:12]}... {g['action']}"
        elif "action" in g:
            what = g["action"]
        elif "pkts" in g:
            what = f"{g['proto']} {g['pkts']} pkts {g['bytes']} B"
        else:
            what = g.get("ctype", "")
        yield ev(t, name, g.get("src_ip", ""), g.get("src_port", ""), g.get("dst_ip", ""), g.get("dst_port", ""),
                 g.get("user") or g.get("host", ""), what)


def parse_sysmon(path: pathlib.Path):
    names = {1: "process create", 3: "network connection", 7: "image loaded", 8: "CreateRemoteThread",
             10: "process access", 11: "file create", 13: "registry value set"}
    for line in path.read_text().splitlines():
        e = json.loads(line)
        t = calendar.timegm(time.strptime(e["UtcTime"][:19], "%Y-%m-%d %H:%M:%S")) + float("0." + e["UtcTime"][20:23])
        proc = e.get("Image") or e.get("SourceImage", "")
        detail = (e.get("CommandLine") or e.get("ImageLoaded") or e.get("TargetFilename") or e.get("TargetObject")
                  or (f"{e.get('TargetImage')} access={e.get('GrantedAccess')}" if "TargetImage" in e else "")
                  or f"{e.get('DestinationIp')}:{e.get('DestinationPort')}")
        yield ev(t, f"Endpoint (Sysmon {e['EventID']} {names.get(e['EventID'], '')})", e.get("SourceIp", ""), "",
                 e.get("DestinationIp", ""), e.get("DestinationPort", ""), e["Computer"].split(".")[0],
                 f"{proc.split(chr(92))[-1]}: {detail}")


def main() -> None:
    ap = argparse.ArgumentParser(description="Normalise multi-source security events into one timeline")
    ap.add_argument("-d", "--dir", required=True)
    ap.add_argument("-p", "--parsers", required=True)
    ap.add_argument("--ip", help="only events where this address is source or destination")
    ap.add_argument("--host", help="only events whose host/user field starts with this name (e.g. PC-40)")
    ap.add_argument("--grep", help="regex filter applied to the rendered line")
    ap.add_argument("--stats", action="store_true")
    args = ap.parse_args()
    d = pathlib.Path(args.dir)
    specs = yaml.safe_load(pathlib.Path(args.parsers).read_text())
    stats = {s["tech"]: [0, 0] for s in specs.values()}
    events = []
    if (d / "eve.json").exists():
        events += list(parse_eve(d / "eve.json"))
    for spec in specs.values():
        if (d / spec["file"]).exists():
            events += list(parse_regex(d / spec["file"], spec, stats))
    if (d / "sysmon.jsonl").exists():
        events += list(parse_sysmon(d / "sysmon.jsonl"))
    if args.stats:
        for name, (ok, bad) in stats.items():
            print(f"{name:34} parsed={ok:3d} unparsed={bad:3d}")
        return
    rx = re.compile(args.grep) if args.grep else None
    for e in sorted(events, key=lambda x: x["epoch"]):
        if args.ip and args.ip not in (e["src_ip"], e["dst_ip"]):
            continue
        if args.host and not e["who"].startswith(args.host):
            continue
        src = f"{e['src_ip']}:{e['src_port']}" if e["src_port"] else e["src_ip"]
        dst = f"{e['dst_ip']}:{e['dst_port']}" if e["dst_port"] else e["dst_ip"]
        flow = f"{src} -> {dst}" if src or dst else ""
        line = f"{e['ts'][11:23]}  {e['tech'][:34]:34}  {flow:44} {e['who'][:12]:12} {e['what']}"
        if rx and not rx.search(line):
            continue
        print(line)


if __name__ == "__main__":
    main()
