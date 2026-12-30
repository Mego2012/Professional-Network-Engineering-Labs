#!/usr/bin/env python3
"""Regulatory examination readiness: check an evidence pack against the regulator's request list.

Usage:
    python3 exam_readiness.py EVIDENCE_DIR --exam-date YYYY-MM-DD [--period-start YYYY-MM-DD]
    python3 exam_readiness.py EVIDENCE_DIR --write-manifest     # (re)create manifest-sha256.csv

Checks (one per request-list item, see data/request-list.md):
  REQ-01 policy register      approved, review not overdue on the exam date, required policy set present
  REQ-02 AML/CTF training     >= 95% current completion for in-scope staff
  REQ-03 privacy requests     every request closed within 30 days of receipt (or extension recorded)
  REQ-04 legal holds          no purge deleted records of a held matter after the hold date
  REQ-05 attestations         every quarter of the period signed, exceptions explained
  REQ-06 continuity test      BCP/DR test within 12 months of the exam date and RTO met
  REQ-07 processors           every critical processor has a current attestation and a signed DPA
  REQ-08 evidence integrity   every file matches manifest-sha256.csv
Standard library only.
"""
from __future__ import annotations

import argparse
import csv
import datetime as dt
import hashlib
import sys
from pathlib import Path

REQUIRED_POLICIES = {"information-security", "aup", "byod", "clean-desk", "incident-response",
                     "data-classification-retention", "access-control", "data-disposal",
                     "vulnerability-disclosure", "privacy"}


def read(path: Path) -> list[dict[str, str]]:
    with path.open(newline="", encoding="utf-8") as fh:
        return [{k.strip(): (v or "").strip() for k, v in r.items() if k} for r in csv.DictReader(fh)]


def d(text: str) -> dt.date:
    return dt.date.fromisoformat(text)


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def check(ev: Path, exam: dt.date, start: dt.date) -> dict[str, list[str]]:
    out: dict[str, list[str]] = {f"REQ-0{i}": [] for i in range(1, 9)}
    pol = read(ev / "policy-register.csv")
    for p in pol:
        if p["status"] != "approved":
            out["REQ-01"].append(f"{p['id']} status {p['status']}")
        if d(p["next_review"]) < exam:
            out["REQ-01"].append(f"{p['id']} review overdue on exam date ({p['next_review']})")
    missing = REQUIRED_POLICIES - {p["covers"] for p in pol if p["status"] == "approved"}
    out["REQ-01"] += [f"required policy missing: {m}" for m in sorted(missing)]

    tr = read(ev / "aml-training.csv")
    scope = [t for t in tr if t["in_scope"] == "yes"]
    current = [t for t in scope if t["completed_on"] and (exam - d(t["completed_on"])).days <= 365]
    rate = len(current) / len(scope)
    if rate < 0.95:
        out["REQ-02"].append(f"AML/CTF completion {rate:.0%} ({len(current)}/{len(scope)}) below 95%")

    for r in read(ev / "dsar-log.csv"):
        limit = 30 + (60 if r["extension_recorded"] == "yes" else 0)
        if not r["closed"]:
            if (exam - d(r["received"])).days > limit:
                out["REQ-03"].append(f"{r['ticket']} still open after {(exam - d(r['received'])).days} days")
        elif (d(r["closed"]) - d(r["received"])).days > limit:
            out["REQ-03"].append(f"{r['ticket']} closed after {(d(r['closed']) - d(r['received'])).days} days")

    holds = {h["matter"]: h for h in read(ev / "legal-holds.csv")}
    for p in read(ev / "purge-log.csv"):
        h = holds.get(p["matter"])
        if h and int(p["records"]) > 0 and d(p["date"]) >= d(h["placed"]) and (not h["released"] or d(p["date"]) < d(h["released"])):
            out["REQ-04"].append(f"purge on {p['date']} deleted {p['records']} record(s) of held matter {p['matter']}")

    att = read(ev / "attestations.csv")
    quarters = {a["period"] for a in att if a["signed_on"]}
    q = start
    while q <= exam:
        label = f"{q.year}-Q{(q.month - 1) // 3 + 1}"
        end_of_q = dt.date(q.year + (q.month > 9), ((q.month - 1) // 3 * 3 + 3) % 12 + 1, 1) - dt.timedelta(days=1)
        if end_of_q < exam and label not in quarters:
            out["REQ-05"].append(f"{label} attestation missing or unsigned")
        q = end_of_q + dt.timedelta(days=1)
    for a in att:
        if a["signed_on"] and a["exceptions"] and not a["exception_actions"]:
            out["REQ-05"].append(f"{a['period']} exception without action: {a['exceptions']}")

    tests = read(ev / "continuity-tests.csv")
    recent = [t for t in tests if (exam - d(t["date"])).days <= 365]
    if not recent:
        out["REQ-06"].append("no continuity test in the 12 months before the exam")
    for t in recent:
        if float(t["achieved_rto_h"]) > float(t["target_rto_h"]):
            out["REQ-06"].append(f"{t['date']} {t['scope']}: RTO {t['achieved_rto_h']} h > target {t['target_rto_h']} h, "
                                 f"remediation: {t['remediation'] or 'NONE'}")

    for v in read(ev / "processors.csv"):
        if v["critical"] != "yes":
            continue
        if not v["dpa_signed"]:
            out["REQ-07"].append(f"{v['processor']}: no signed data processing agreement")
        if not v["attestation_valid_to"] or d(v["attestation_valid_to"]) < exam:
            out["REQ-07"].append(f"{v['processor']}: attestation not current on exam date")

    man = ev / "manifest-sha256.csv"
    if not man.exists():
        out["REQ-08"].append("manifest-sha256.csv missing")
    else:
        listed = {r["file"]: r["sha256"] for r in read(man)}
        for f in sorted(ev.glob("*.csv")):
            if f.name == man.name:
                continue
            if f.name not in listed:
                out["REQ-08"].append(f"{f.name} not in manifest")
            elif listed[f.name] != sha(f):
                out["REQ-08"].append(f"{f.name} changed after the manifest was created")
    return out


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n", 1)[0])
    ap.add_argument("evidence", type=Path)
    ap.add_argument("--exam-date", type=dt.date.fromisoformat)
    ap.add_argument("--period-start", type=dt.date.fromisoformat, default=dt.date(2026, 1, 1))
    ap.add_argument("--write-manifest", action="store_true")
    a = ap.parse_args()
    if a.write_manifest:
        with (a.evidence / "manifest-sha256.csv").open("w", newline="", encoding="utf-8") as fh:
            w = csv.writer(fh)
            w.writerow(["file", "sha256"])
            for f in sorted(a.evidence.glob("*.csv")):
                if f.name != "manifest-sha256.csv":
                    w.writerow([f.name, sha(f)])
        print("manifest written")
        return 0
    if not a.exam_date:
        ap.error("--exam-date is required")
    res = check(a.evidence, a.exam_date, a.period_start)
    for req, items in res.items():
        print(f"{req} {'READY' if not items else 'GAP'}")
        for i in items:
            print(f"   - {i}")
    gaps = sum(1 for v in res.values() if v)
    print(f"Readiness: {8 - gaps}/8 requests ready")
    return 1 if gaps else 0


if __name__ == "__main__":
    sys.exit(main())
