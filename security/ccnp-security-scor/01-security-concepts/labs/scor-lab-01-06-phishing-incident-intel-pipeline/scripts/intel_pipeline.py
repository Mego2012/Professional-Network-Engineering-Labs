#!/usr/bin/env python3
"""Partner threat-intel consumption pipeline: STIX 2.1 bundle -> policy -> FMC network group + DNS list.

Configuration (JSON) controls the consumption policy:
  min_confidence      drop indicators below this STIX confidence (0-100)
  default_ttl_days    expiry applied when an indicator has no valid_until (null = never expires)
  honour_revoked      drop indicators with "revoked": true
  allowlist_prefixes  own/partner networks that must never be blocked (CIDR list)
  allowlist_domains   own domains that must never be blocked (suffix match)
  group               FMC network group name
  verify_tls          verify the FMC certificate (must be true outside a localhost mock)
FMC credentials and URL come from FMC_URL / FMC_USER / FMC_PASS (see lab 01-04 fmc_client.py).

Usage:
  python3 intel_pipeline.py CONFIG BUNDLE --now 2026-12-10 [--push]
"""
from __future__ import annotations

import argparse
import ipaddress
import json
import os
import re
import sys
from datetime import datetime, timedelta, timezone
from pathlib import Path

LAB_0104 = Path(__file__).resolve().parents[2] / "scor-lab-01-04-threat-intel-zero-trust-api" / "scripts"
PAT = re.compile(r"\[(ipv4-addr|domain-name):value = '([^']+)'\]")


def parse_ts(s: str) -> datetime:
    return datetime.strptime(s, "%Y-%m-%dT%H:%M:%S.%fZ").replace(tzinfo=timezone.utc)


def decide(o: dict, cfg: dict, now: datetime) -> tuple[str, str, str]:
    """Return (verdict, type, value); verdict is ACCEPT or a SKIP reason."""
    m = PAT.fullmatch(o.get("pattern", ""))
    if not m:
        return "SKIP unsupported pattern", "", o.get("pattern", "")
    kind, value = m.groups()
    if cfg["honour_revoked"] and o.get("revoked"):
        return "SKIP revoked", kind, value
    if "valid_until" in o:
        until = parse_ts(o["valid_until"])
    elif cfg["default_ttl_days"] is not None:
        until = parse_ts(o["valid_from"]) + timedelta(days=cfg["default_ttl_days"])
    else:
        until = None
    if until is not None and until <= now:
        return "SKIP expired", kind, value
    if o.get("confidence", 0) < cfg["min_confidence"]:
        return f"SKIP confidence {o.get('confidence', 0)}", kind, value
    if kind == "ipv4-addr":
        ip = ipaddress.ip_address(value)
        if any(ip in ipaddress.ip_network(p) for p in cfg["allowlist_prefixes"]):
            return "SKIP allow-listed network", kind, value
    else:
        if any(value == d or value.endswith("." + d) for d in cfg["allowlist_domains"]):
            return "SKIP allow-listed domain", kind, value
    return "ACCEPT" + ("" if until else " (never expires!)"), kind, value


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("config")
    ap.add_argument("bundle")
    ap.add_argument("--now", required=True)
    ap.add_argument("--push", action="store_true", help="create the FMC group (needs FMC_* variables)")
    a = ap.parse_args()
    cfg = json.loads(Path(a.config).read_text(encoding="utf-8"))
    bundle = json.loads(Path(a.bundle).read_text(encoding="utf-8"))
    now = datetime.strptime(a.now, "%Y-%m-%d").replace(tzinfo=timezone.utc)
    ips, domains = [], []
    for o in bundle["objects"]:
        if o.get("type") != "indicator":
            continue
        verdict, kind, value = decide(o, cfg, now)
        print(f"{verdict:34} {kind:12} {value}")
        if verdict.startswith("ACCEPT"):
            (ips if kind == "ipv4-addr" else domains).append(value)
    print(f"-> firewall group {cfg['group']}: {ips}")
    print(f"-> DNS-layer block list: {domains}")
    if not cfg["verify_tls"]:
        print("WARNING verify_tls=false: FMC certificate is not checked (acceptable only for a localhost mock)")
    if a.push:
        sys.path.insert(0, str(LAB_0104))
        import fmc_client  # noqa: PLC0415
        fmc = fmc_client.FMC(os.environ["FMC_URL"], os.environ["FMC_USER"], os.environ["FMC_PASS"],
                             verify=os.environ.get("FMC_CA_BUNDLE", True) if cfg["verify_tls"] else False)
        fmc.login()
        g = fmc.block_group(cfg["group"], ips)
        print(f"pushed group {g['name']} with {len(g['objects'])} member(s)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
