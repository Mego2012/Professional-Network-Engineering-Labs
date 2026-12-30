#!/usr/bin/env python3
"""Enterprise exposure-management report for lab 02-13 (stdlib only).

Merges a multi-site asset inventory, vulnerability findings, external attack-surface scans, cloud/SaaS/supplier
posture and the exception (risk acceptance) register; scores residual risk, flags stale data, and builds
remediation waves with due dates.
Usage: python3 exposure_program.py --config ../config/program.json --data ../data
"""
from __future__ import annotations

import argparse
import csv
import json
import sys
from collections import defaultdict
from datetime import date, timedelta
from pathlib import Path

CRIT = {"low": 0.5, "medium": 1.0, "high": 1.5, "critical": 2.0}


def rows(p: Path) -> list[dict]:
    with open(p, newline="", encoding="utf-8") as fh:
        return list(csv.DictReader(fh))


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--config", required=True)
    ap.add_argument("--data", required=True)
    a = ap.parse_args()
    cfg = json.load(open(a.config, encoding="utf-8"))
    d = Path(a.data)
    today = date.fromisoformat(cfg["as_of"])
    assets: dict[str, dict] = {}
    by_key: dict[str, str] = {}
    for r in rows(d / "assets.csv"):
        key = "|".join(r[k] for k in cfg["dedupe_key"])
        if key in by_key:                                  # treated as the same device -> merged
            assets[r["asset_id"]] = {**assets[by_key[key]], "merged_into": by_key[key]}
            continue
        by_key[key] = r["asset_id"]
        assets[r["asset_id"]] = r
    exc = {(r["asset_id"], r["topic"]): r for r in rows(d / "exceptions.csv")}
    items, notes = [], []

    for f in rows(d / "findings.csv"):
        asset = assets[f["asset_id"]]
        if "merged_into" in asset:
            notes.append(f"finding on {f['asset_id']} attributed to {asset['merged_into']} ({asset['site']} {asset['hostname']}) - wrong owner/site")
        risk = float(f["cvss"]) * CRIT[asset["criticality"]] * (cfg["kev_weight"] if f["kev"] == "yes" else 1.0) \
            * (cfg["internet_weight"] if asset["internet_exposed"] == "yes" else 1.0)
        e = exc.get((f["asset_id"], f["topic"]))
        status = "open"
        if e:
            valid = date.fromisoformat(e["expires"]) >= today
            if valid or cfg["honor_expired_exceptions"]:
                risk *= cfg["exception_residual_factor"]
                status = f"accepted until {e['expires']}" + ("" if valid else " (EXPIRED!)")
            else:
                status = f"exception EXPIRED {e['expires']} - back to open"
        items.append({"site": asset["site"], "asset": asset["hostname"], "topic": f["topic"], "finding": f["finding"],
                      "risk": risk, "kev": f["kev"] == "yes", "status": status, "detected": f["detected"]})

    for s in {r["site"] for r in rows(d / "external-scan.csv")}:
        last = max(date.fromisoformat(r["scan_date"]) for r in rows(d / "external-scan.csv") if r["site"] == s)
        age = (today - last).days
        if cfg["max_scan_age_days"] and age > cfg["max_scan_age_days"]:
            items.append({"site": s, "asset": "external attack surface", "topic": "2.4.e",
                          "finding": f"external scan {age} days old - exposure UNKNOWN, rescan", "risk": 20.0, "kev": False,
                          "status": "open", "detected": str(today)})
    if "cloud" in cfg["include_sources"]:
        c = json.load(open(d / "cloud.json", encoding="utf-8"))
        for b in c["buckets"]:
            if b["public"] and not b["intended_public"]:
                items.append({"site": "CLOUD", "asset": b["name"], "topic": "2.4.u", "finding": "bucket publicly readable",
                              "risk": 24.0, "kev": False, "status": "open", "detected": str(today)})
        for g in c["security_groups"]:
            for i in g["ingress"]:
                if i["cidr"] == "0.0.0.0/0" and i["port"] in (22, 3389):
                    items.append({"site": "CLOUD", "asset": g["name"], "topic": "2.4.s",
                                  "finding": f"port {i['port']} open to the Internet (misconfiguration)", "risk": 22.0,
                                  "kev": False, "status": "open", "detected": str(today)})
        for r in c["repositories"]:
            if r["visibility"] == "public" and r["secrets_found"]:
                items.append({"site": "CLOUD", "asset": r["name"], "topic": "2.4.t",
                              "finding": f"{r['secrets_found']} secrets in a public repository", "risk": 21.0, "kev": False,
                              "status": "open", "detected": str(today)})
        for s in c["saas_unsanctioned"]:
            items.append({"site": "CLOUD", "asset": s["service"], "topic": "2.4.n",
                          "finding": f"unsanctioned SaaS used by {s['users']} users (shadow IT)", "risk": 9.0, "kev": False,
                          "status": "open", "detected": str(today)})
        for s in c["suppliers"]:
            if not s["mfa"]:
                items.append({"site": "CLOUD", "asset": s["name"], "topic": "2.3.i",
                              "finding": f"supplier with {s['access']} and no MFA; last review {s['last_review']}",
                              "risk": 26.0, "kev": False, "status": "open", "detected": str(today)})

    def wave(i: dict) -> int:
        if i["status"].startswith("accepted"):
            return 4
        if i["risk"] >= cfg["wave1_min_risk"] or i["kev"]:
            return 1
        return 2 if i["risk"] >= cfg["wave2_min_risk"] else 3

    print(f"{'wave':<5}{'due':<11}{'risk':>6} {'site':<6}{'asset':<24}{'topic':<7}finding / status")
    for i in sorted(items, key=lambda x: (wave(x), -x["risk"])):
        w = wave(i)
        due = "-" if w == 4 else str(today + timedelta(days=cfg["wave_days"][str(w)]))
        print(f"{w:<5}{due:<11}{i['risk']:>6.1f} {i['site']:<6}{i['asset'][:23]:<24}{i['topic']:<7}{i['finding'][:62]}"
              + ("" if i["status"] == "open" else f" [{i['status']}]"))
    per_site = defaultdict(float)
    for i in items:
        per_site[i["site"]] += i["risk"]
    print("\nresidual exposure by site: " + ", ".join(f"{s}={v:.0f}" for s, v in sorted(per_site.items(), key=lambda x: -x[1])))
    waves = defaultdict(int)
    for i in items:
        waves[wave(i)] += 1
    print(f"items: {len(items)}; wave counts: {dict(sorted(waves.items()))}")
    for n in notes:
        print("NOTE:", n)
    return 0


if __name__ == "__main__":
    sys.exit(main())
