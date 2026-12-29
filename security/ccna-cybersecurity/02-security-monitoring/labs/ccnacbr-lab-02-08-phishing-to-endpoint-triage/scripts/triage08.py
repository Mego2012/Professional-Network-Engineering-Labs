#!/usr/bin/env python3
"""Endpoint triage helper for lab 02-08.

  tree     sysmon.jsonl          process tree (EventID 1) with decoded -EncodedCommand payloads
  net      sysmon.jsonl          network connections per process with interval statistics (beacon check)
  files    sysmon.jsonl          file create/delete bursts per process (ransomware behaviour check)
  crashes  app-events.jsonl      repeated application crashes and their exception codes

Usage: python3 triage08.py tree case/sysmon.jsonl
"""
from __future__ import annotations

import base64
import json
import re
import statistics
import sys
from collections import defaultdict
from datetime import datetime
from itertools import pairwise

LOLBINS = ("powershell.exe", "cmd.exe", "wscript.exe", "cscript.exe", "mshta.exe", "rundll32.exe", "regsvr32.exe",
           "schtasks.exe", "vssadmin.exe", "certutil.exe", "bitsadmin.exe", "wmic.exe")
EXCEPTIONS = {"0xc0000005": "access violation (invalid memory read/write)",
              "0xc0000409": "stack buffer overrun detected (/GS cookie or fail-fast)",
              "0xc00000fd": "stack overflow (exhausted stack, e.g. deep recursion)"}


def load(path: str) -> list[dict]:
    return [json.loads(line) for line in open(path, encoding="utf-8") if line.strip()]


def when(e: dict) -> datetime:
    return datetime.fromisoformat((e.get("UtcTime") or e["TimeCreated"]).replace("Z", "+00:00"))


def name(path: str) -> str:
    return path.rsplit("\\", 1)[-1]


def tree(events: list[dict]) -> None:
    procs = [e for e in events if e["EventID"] == 1]
    children = defaultdict(list)
    pids = {p["ProcessId"] for p in procs}
    for p in procs:
        children[p["ParentProcessId"]].append(p)

    def show(p: dict, depth: int) -> None:
        img = name(p["Image"])
        flag = "  <-- LOLBin" if img.lower() in LOLBINS else ""
        print(f"{'   ' * depth}{p['UtcTime']} [{p['ProcessId']}] {img}{flag}")
        print(f"{'   ' * depth}    cmd: {p['CommandLine'][:110]}")
        m = re.search(r"-e(nc(odedcommand)?)?\s+([A-Za-z0-9+/=]{20,})", p["CommandLine"], re.I)
        if m:
            print(f"{'   ' * depth}    decoded: {base64.b64decode(m.group(3)).decode('utf-16-le')}")
        for c in children[p["ProcessId"]]:
            show(c, depth + 1)

    for p in procs:
        if p["ParentProcessId"] not in pids:
            print(f"(parent {p['ParentProcessId']} {name(p['ParentImage'])} - started before the log window)")
            show(p, 1)


def net(events: list[dict]) -> None:
    by = defaultdict(list)
    for e in events:
        if e["EventID"] == 3:
            by[(name(e["Image"]), e["DestinationHostname"] or e["DestinationIp"], e["DestinationPort"])].append(when(e))
    for (img, dst, port), ts in by.items():
        gaps = [(b - a).total_seconds() for a, b in pairwise(ts)]
        if len(gaps) >= 3:
            mean = statistics.mean(gaps)
            cv = statistics.pstdev(gaps) / mean
            verdict = "BEACON-LIKE" if cv < 0.1 else "irregular"
            print(f"{img:16} -> {dst}:{port} connections={len(ts)} mean_gap={mean:.0f}s cv={cv:.3f} {verdict}")
        else:
            print(f"{img:16} -> {dst}:{port} connections={len(ts)}")


def files(events: list[dict]) -> None:
    by = defaultdict(lambda: {"create": 0, "delete": 0, "ext": defaultdict(int), "notes": [], "first": None, "last": None})
    for e in events:
        if e["EventID"] in (11, 23):
            b = by[name(e["Image"])]
            t = when(e)
            b["first"] = b["first"] or t
            b["last"] = t
            if e["EventID"] == 11:
                b["create"] += 1
                b["ext"][e["TargetFilename"].rsplit(".", 1)[-1].lower()] += 1
                if re.search(r"(how_to|recover|readme|decrypt)", e["TargetFilename"], re.I):
                    b["notes"].append(e["TargetFilename"])
            else:
                b["delete"] += 1
    for img, b in by.items():
        secs = max((b["last"] - b["first"]).total_seconds(), 1)
        rate = (b["create"] + b["delete"]) / secs
        top = max(b["ext"].items(), key=lambda kv: kv[1])
        print(f"{img:16} creates={b['create']} deletes={b['delete']} rate={rate:.1f}/s top_ext=.{top[0]}({top[1]}) notes={b['notes']}")
        if rate > 1 and b["delete"] > 10:
            print("    -> mass write+delete with a new extension and a note file: RANSOMWARE BEHAVIOUR")


def crashes(events: list[dict]) -> None:
    for e in events:
        code = re.search(r"Exception code: (0x[0-9a-f]+)", e["Message"])
        extra = f" -> {EXCEPTIONS.get(code.group(1), 'see vendor docs')}" if code else ""
        print(f"{e['TimeCreated']} {e['Computer']} {e['EventID']} {e['Message'][:90]}{extra}")


def main() -> None:
    if len(sys.argv) != 3 or sys.argv[1] not in ("tree", "net", "files", "crashes"):
        sys.exit(__doc__)
    {"tree": tree, "net": net, "files": files, "crashes": crashes}[sys.argv[1]](load(sys.argv[2]))


if __name__ == "__main__":
    main()
