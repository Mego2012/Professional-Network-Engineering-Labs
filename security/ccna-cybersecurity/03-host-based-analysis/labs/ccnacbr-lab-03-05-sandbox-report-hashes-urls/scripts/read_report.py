#!/usr/bin/env python3
"""Summarise a lab-sandbox/1 report: hashes, verdict, systems, events and networking, plus defanged IOCs.

Usage: python3 read_report.py REPORT.json [--sample FILE]   (with --sample, the file's hashes are checked against the report)
"""
from __future__ import annotations

import argparse
import hashlib
import json
import re
from pathlib import Path


def defang(s: str) -> str:
    s = s.replace("http://", "hxxp://").replace("https://", "hxxps://")
    s = re.sub(r"(\d+)\.(\d+)\.(\d+)\.(\d+)", r"\1.\2.\3[.]\4", s)
    return re.sub(r"\.(example(?:\.net)?)\b", r"[.]\1", s)


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("report", type=Path)
    ap.add_argument("--sample", type=Path)
    a = ap.parse_args()
    r = json.loads(a.report.read_text())
    t, v, env = r["target"], r["verdict"], r["analysis"]["environment"]
    print(f"== target {t['filename']} ({t['type']}, {t['size']} bytes)")
    for h in ("md5", "sha1", "sha256"):
        line = f"   {h:6} {t[h]}"
        if a.sample:
            data = a.sample.read_bytes()
            calc = hashlib.new(h, data).hexdigest()
            line += "  MATCH" if calc == t[h] else f"  DIFFERENT (sample {calc})"
        print(line)
    print(f"== verdict {v['classification']} {v['score']}/{v['max']} ({v['family_guess']})")
    print(f"== system  {env['os']} host={env['hostname']} user={env['user']} network={env['network']}")
    print("== events")
    for p in r["processes"]:
        print(f"   process {p['pid']} <- {p['ppid']}: {p['cmdline']}")
    for f in r["files"]:
        print(f"   file {f['op']}: {f['path']}" + (f"  sha256={f['sha256'][:16]}..." if "sha256" in f else ""))
    for k in r["registry"]:
        print(f"   registry {k['op']}: {k['key']}\\{k['value']} = {k['data']}")
    for s in sorted(r["signatures"], key=lambda s: -s["severity"]):
        print(f"   sig[{s['severity']}] {s['name']}: {s['description']}")
    print("== networking (defanged)")
    for d in r["network"]["dns"]:
        print(f"   dns  {defang(d['query'])} -> {defang(d['answer'])}")
    for h in r["network"]["http"]:
        print(f"   http +{h['time_offset_s']:>6}s {h['method']:4} {defang(h['url'])} {h['status']} {h.get('note', '')}")
    print(f"== ATT&CK {', '.join(r['mitre_attack'])}")


if __name__ == "__main__":
    main()
