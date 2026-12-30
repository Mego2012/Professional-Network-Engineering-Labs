#!/usr/bin/env python3
"""Defense-in-depth and Zero Trust gap assessment (Security+ lab 01-13).

  did_assess.py <estate.yaml>

For every asset it reports: covered layers, control types (prevent / detect / correct / deter / direct /
compensate), controls that exist on paper only (backups never tested, logs never reviewed), compensating
controls without a documented gap, and Zero Trust / AAA problems (shared accounts break non-repudiation,
standing admin rights break least privilege, network-location trust, no MFA). Scores are 0-100 per asset.
Requires PyYAML.
"""
from __future__ import annotations

import sys

import yaml

LAYERS = ["policy", "people", "physical", "network", "host", "identity", "data"]
CORE_TYPES = ["preventive", "detective", "corrective"]
IMPLICIT_TRUST = ("vlan", "lan", "anything in", "internal")


def assess(a: dict) -> tuple[int, list[str]]:
    f: list[str] = []
    ctrls = a.get("controls", [])
    layers = {c["layer"] for c in ctrls}
    types = {t for c in ctrls for t in c.get("types", [])}
    missing_layers = [la for la in ("identity", "network", "host", "data") if la not in layers]
    if missing_layers:
        f.append("no control on layer(s): " + ", ".join(missing_layers))
    for t in CORE_TYPES:
        if t not in types:
            f.append(f"no {t} control")
    for c in ctrls:
        if "corrective" in c.get("types", []) and c.get("tested") is False:
            f.append(f"'{c['name']}' never tested - corrective on paper only")
        if "detective" in c.get("types", []) and c.get("reviewed") is False:
            f.append(f"'{c['name']}' collected but never reviewed - no real detection/accounting")
        if "compensating" in c.get("types", []) and not c.get("compensates_for"):
            f.append(f"'{c['name']}' compensating control without documented gap/risk acceptance")
        if not c.get("types"):
            f.append(f"'{c['name']}' is a constraint, not a control (no type)")
    acc = a.get("access", {})
    if acc.get("shared_accounts"):
        f.append(f"shared account(s) {acc['shared_accounts']} - no individual accountability / non-repudiation")
    if acc.get("standing_admins", 0) > 2:
        f.append(f"{acc['standing_admins']} standing admins - use just-in-time elevation (least privilege)")
    if any(k in acc.get("trust_model", "").lower() for k in IMPLICIT_TRUST):
        f.append(f"implicit trust by network location ('{acc['trust_model']}') - Zero Trust: verify every request")
    if not acc.get("mfa"):
        f.append("no MFA for access - authentication relies on one factor")
    cia = set(a.get("cia_priority", []))
    if "A" in cia and not any("corrective" in c.get("types", []) for c in ctrls):
        f.append("availability is a priority but no corrective/recovery control exists")
    score = max(0, 100 - 10 * len(f))
    return score, f


def main(argv: list[str]) -> int:
    if len(argv) != 1:
        print(__doc__)
        return 2
    est = yaml.safe_load(open(argv[0], encoding="utf-8"))
    worst = 100
    for a in est["assets"]:
        score, f = assess(a)
        worst = min(worst, score)
        layers = sorted({c["layer"] for c in a.get("controls", [])}, key=LAYERS.index)
        print(f"{a['name']}  score {score}/100  layers: {', '.join(layers)}")
        for x in f:
            print(f"   - {x}")
    print(f"\nLowest asset score: {worst} (target >= 80 for every critical asset)")
    return 0 if worst >= 80 else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
