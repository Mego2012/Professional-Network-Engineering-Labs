#!/usr/bin/env python3
"""Consume a STIX 2.1 bundle and produce enforcement lists, applying consumption policy.

Policy: drop revoked or expired indicators, drop confidence below --min-confidence, and route each
indicator type to the control that can enforce it:
  ipv4-addr   -> firewall network-object group (fmc_client.py block-group)   ipv4.txt
  domain-name -> DNS-layer destination block list (Umbrella / Secure Access, or RPZ)  domains.txt
  file hash   -> endpoint / AMP-style simple custom detection list            sha256.txt
Usage: python3 stix_consume.py bundle.json --now 2026-12-10 --min-confidence 50 --out out/
"""
from __future__ import annotations

import argparse
import json
import re
from datetime import datetime, timezone
from pathlib import Path

PAT = re.compile(r"\[(ipv4-addr|domain-name):value = '([^']+)'\]|\[file:hashes\.'SHA-256' = '([0-9a-f]{64})'\]")


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("bundle")
    ap.add_argument("--now", default=None, help="evaluation date YYYY-MM-DD (default: today, UTC)")
    ap.add_argument("--min-confidence", type=int, default=50)
    ap.add_argument("--out", default="out")
    a = ap.parse_args()
    now = datetime.strptime(a.now, "%Y-%m-%d").replace(tzinfo=timezone.utc) if a.now else datetime.now(timezone.utc)
    with open(a.bundle, encoding="utf-8") as fh:
        bundle = json.load(fh)
    lists: dict[str, list[str]] = {"ipv4.txt": [], "domains.txt": [], "sha256.txt": []}
    for o in bundle.get("objects", []):
        if o.get("type") != "indicator":
            continue
        until = datetime.strptime(o["valid_until"], "%Y-%m-%dT%H:%M:%S.%fZ").replace(tzinfo=timezone.utc)
        m = PAT.fullmatch(o["pattern"])
        reason = ("revoked" if o.get("revoked") else "expired" if until <= now
                  else f"confidence {o.get('confidence', 0)} < {a.min_confidence}"
                  if o.get("confidence", 0) < a.min_confidence else "unsupported pattern" if not m else "")
        if reason:
            print(f"SKIP   {o['pattern'][:60]:60} {reason}")
            continue
        if m.group(1) == "ipv4-addr":
            lists["ipv4.txt"].append(m.group(2))
        elif m.group(1) == "domain-name":
            lists["domains.txt"].append(m.group(2))
        else:
            lists["sha256.txt"].append(m.group(3))
        print(f"ACCEPT {o['pattern'][:60]:60} conf={o['confidence']} until={o['valid_until'][:10]}")
    out = Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    for name, values in lists.items():
        (out / name).write_text("".join(v + "\n" for v in values), encoding="utf-8")
        print(f"wrote {out / name} ({len(values)})")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
