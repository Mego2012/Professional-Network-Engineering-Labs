#!/usr/bin/env python3
"""Build one UTC timeline from Suricata eve.json, Sysmon JSON lines, the FW1 RFC 5424 log and the AV log (Lab 04-08).

Usage: python3 timeline.py -d case [--eve ids/eve.json] [--grep REGEX] [--from HH:MM] [--to HH:MM] [--no-flows]
Each row: UTC time | source technology | who (host or IP:port) | what.
"""
from __future__ import annotations

import argparse
import json
import pathlib
import re

FW_RE = re.compile(r"^<\d+>1 (?P<ts>\S+) (?P<host>\S+) \S+ - - - action=(?P<action>\w+) proto=(?P<proto>\w+) "
                   r"src=(?P<src>[\d.]+:\d+) dst=(?P<dst>[\d.]+:\d+)(?P<rest>.*)$")
AV_RE = re.compile(r"^(?P<ts>\S+) (?P<host>\S+) (?P<what>.*)$")


def hhmmss(ts: str) -> str:
    """Normalise ISO-8601 / Suricata timestamps to 'HH:MM:SS.mmm' (all sources are UTC in this lab)."""
    m = re.search(r"T(\d\d:\d\d:\d\d(?:\.\d{1,3})?)", ts)
    return (m.group(1) + ".000")[:12] if m else ts


def from_eve(path: pathlib.Path, no_flows: bool):
    for line in path.read_text().splitlines():
        e = json.loads(line)
        et, ts = e.get("event_type"), hhmmss(e.get("timestamp", ""))
        who = f"{e.get('src_ip')}:{e.get('src_port')} -> {e.get('dest_ip')}:{e.get('dest_port')}"
        if et == "alert":
            yield ts, "IDS alert (Suricata)", who, f"[{e['alert']['signature_id']}] {e['alert']['signature']}"
        elif et == "http":
            h = e["http"]
            yield ts, "IDS http log", who, f"{h.get('http_method')} {h.get('hostname')}{h.get('url')} " \
                                         f"UA={h.get('http_user_agent', '-')[:40]} status={h.get('status', '-')}"
        elif et == "fileinfo" and e["fileinfo"].get("size", 0) > 300:
            f = e["fileinfo"]
            yield ts, "IDS file log", who, f"{f.get('filename')} {f.get('size')} B sha256={f.get('sha256', 'n/a')[:16]}"
        elif et == "smtp" and e.get("smtp", {}).get("mail_from"):
            yield ts, "IDS smtp log", who, f"MAIL FROM {e['smtp']['mail_from']} RCPT {','.join(e['smtp'].get('rcpt_to', []))}"
        elif et == "dns" and e["dns"].get("type") == "answer":
            ans = ",".join(a.get("rdata", "") for a in e["dns"].get("answers", []))
            yield ts, "IDS dns log", who, f"{e['dns']['rrname']} -> {ans}"
        elif et == "flow" and not no_flows:
            fl = e["flow"]
            yield hhmmss(fl.get("start", "")), "IDS flow", who, f"{e.get('proto')} {e.get('app_proto', '-')} " \
                f"{fl.get('pkts_toserver')}/{fl.get('pkts_toclient')} pkts {fl.get('bytes_toserver')}/{fl.get('bytes_toclient')} B"


def from_sysmon(path: pathlib.Path):
    names = {1: "process create", 3: "network connect", 11: "file create", 13: "registry set"}
    for line in path.read_text().splitlines():
        e = json.loads(line)
        conn = f"{e['SourceIp']} -> {e['DestinationIp']}:{e['DestinationPort']} image={e['Image']}" \
            if e.get("DestinationIp") else ""
        what = e.get("CommandLine") or e.get("TargetFilename") or e.get("TargetObject") or conn
        extra = f" parent={pathlib.PureWindowsPath(e['ParentImage']).name}" if e.get("ParentImage") else ""
        extra += f" user={e['User']}" if e.get("User") else ""
        extra += f" {e['Hashes'][:23]}..." if e.get("Hashes") else ""
        yield (hhmmss(e["UtcTime"]), f"Endpoint Sysmon {e['EventID']} {names.get(e['EventID'], '')}".strip(),
               e["Computer"].split(".")[0], f"{what}{extra}")


def from_fw(path: pathlib.Path):
    for line in path.read_text().splitlines():
        m = FW_RE.match(line)
        if m:
            yield (hhmmss(m["ts"]), "Firewall FW1", f"{m['src']} -> {m['dst']}",
                   f"{m['action']} {m['proto']}{m['rest']}")


def from_av(path: pathlib.Path):
    for line in path.read_text().splitlines():
        m = AV_RE.match(line)
        if m:
            yield hhmmss(m["ts"]), "Antivirus", m["host"], m["what"]


def main() -> None:
    ap = argparse.ArgumentParser(description="Lab 04-08 timeline builder")
    ap.add_argument("-d", "--dir", default="case")
    ap.add_argument("--eve", default=None, help="path to eve.json (default: <dir>/../ids/eve.json if present)")
    ap.add_argument("--grep", default=None, help="regular expression applied to the whole row")
    ap.add_argument("--from", dest="t_from", default="00:00")
    ap.add_argument("--to", dest="t_to", default="23:59:59.999")
    ap.add_argument("--no-flows", action="store_true", help="hide Suricata flow records")
    args = ap.parse_args()
    d = pathlib.Path(args.dir)
    rows = list(from_sysmon(d / "sysmon.jsonl")) + list(from_fw(d / "fw1.log")) + list(from_av(d / "av.log"))
    eve = pathlib.Path(args.eve) if args.eve else d.parent / "ids" / "eve.json"
    if eve.exists():
        rows += list(from_eve(eve, args.no_flows))
    rx = re.compile(args.grep, re.I) if args.grep else None
    for ts, src, who, what in sorted(rows):
        row = f"{ts}  {src:<28} {who:<40} {what}"
        if args.t_from <= ts <= args.t_to + "~" and (rx is None or rx.search(row)):
            print(row)


if __name__ == "__main__":
    main()
