#!/usr/bin/env python3
"""Explain Investigate-style domain records in plain language and suggest an action.

The THRESHOLDS below are this lab's teaching choices, not Cisco values. Cisco publishes the meaning and range of each
score; the decision rules are yours to tune.

Usage: python3 investigate_triage.py ../data/investigate-samples.json [--today 2026-12-30] [--domain NAME]
"""
from __future__ import annotations

import argparse
import datetime as dt
import json
import sys

THRESHOLDS = {
    "risk_high": 70,        # risk_score 0..100, higher = riskier
    "risk_medium": 40,
    "dga": -50.0,           # dga_score -100..0, closer to -100 = more algorithm-like
    "perplexity": 0.8,      # 0..1, higher = less like natural-language names
    "securerank2": -10.0,   # about -100..+100, negative = suspicious query pattern
    "rip": -30.0,           # IP-space reputation, more negative = worse neighbourhood
    "young_days": 30,
}
STATUS = {-1: "malicious", 0: "unclassified", 1: "benign"}


def explain(domain: str, rec: dict, today: dt.date) -> dict:
    cat, sec, risk = rec["categorization"], rec["security"], rec["risk_score"]
    reasons: list[str] = []
    status = STATUS.get(cat["status"], "unknown")
    if cat["security_categories"]:
        reasons.append("security categories: " + ", ".join(cat["security_categories"]))
    score = risk["risk_score"]
    if score >= THRESHOLDS["risk_high"]:
        top = sorted(risk["indicators"], key=lambda i: -i["normalized_score"])[:2]
        reasons.append(f"risk score {score} driven by " + ", ".join(f"{i['indicator']}={i['normalized_score']}" for i in top))
    if sec["dga_score"] <= THRESHOLDS["dga"]:
        reasons.append(f"DGA-like name (dga_score {sec['dga_score']})")
    if sec["perplexity"] >= THRESHOLDS["perplexity"]:
        reasons.append(f"random-looking label (perplexity {sec['perplexity']})")
    if sec["securerank2"] <= THRESHOLDS["securerank2"]:
        reasons.append(f"suspicious query pattern (securerank2 {sec['securerank2']})")
    if sec["rip_score"] <= THRESHOLDS["rip"]:
        reasons.append(f"hosted in bad IP space (rip_score {sec['rip_score']})")
    if sec["fastflux"]:
        reasons.append("fast-flux answers (check whether it is a legitimate CDN)")
    age = (today - dt.date.fromisoformat(rec["whois"]["created"])).days
    if age <= THRESHOLDS["young_days"]:
        reasons.append(f"registered {age} day(s) ago")
    if sec.get("attack"):
        reasons.append(f"associated attack/threat: {sec['attack']} ({sec['threat_type']})")

    if status == "malicious" or (score >= THRESHOLDS["risk_high"] and len(reasons) >= 3):
        action = "block"
    elif score >= THRESHOLDS["risk_medium"] or (status == "unclassified" and age <= THRESHOLDS["young_days"]):
        action = "investigate"
    else:
        action = "allow"
    return {"domain": domain, "status": status, "risk_score": score, "age_days": age, "action": action, "reasons": reasons}


def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("samples")
    p.add_argument("--today", default=dt.date.today().isoformat())
    p.add_argument("--domain")
    a = p.parse_args(argv)
    data = json.load(open(a.samples, encoding="utf-8"))
    today = dt.date.fromisoformat(a.today)
    for domain, rec in data.items():
        if domain.startswith("_") or (a.domain and domain != a.domain):
            continue
        r = explain(domain, rec, today)
        print(f"{r['domain']:<26} {r['status']:<13} risk={r['risk_score']:>3}  age={r['age_days']:>5}d  -> {r['action'].upper()}")
        for reason in r["reasons"]:
            print(f"{'':<28}- {reason}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
