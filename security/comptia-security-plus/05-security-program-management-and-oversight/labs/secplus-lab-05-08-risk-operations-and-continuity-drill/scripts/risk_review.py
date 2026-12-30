#!/usr/bin/env python3
"""Quarterly risk review: register movement, key risk indicators (KRIs), events and appetite breaches,
printed as a Markdown summary for management oversight.

Usage:
    python3 risk_review.py DATA_DIR [--previous register-q3.csv] [--current register-q4.csv] [--events events.csv]

File options are relative to DATA_DIR (absolute paths also work).

DATA_DIR holds register-q3.csv, register-q4.csv, kris.csv, events.csv and risk-appetite.csv.
Standard library only.
"""
from __future__ import annotations

import argparse
import csv
import sys
from pathlib import Path


def read(path: Path) -> list[dict[str, str]]:
    with path.open(newline="", encoding="utf-8") as fh:
        return [{k.strip(): (v or "").strip() for k, v in r.items() if k} for r in csv.DictReader(fh)]


def rag(k: dict[str, str], value: float) -> str:
    amber, red = float(k["threshold_amber"]), float(k["threshold_red"])
    if k["direction"] == "higher_bad":
        return "RED" if value >= red else "AMBER" if value >= amber else "GREEN"
    return "RED" if value <= red else "AMBER" if value <= amber else "GREEN"


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n", 1)[0])
    ap.add_argument("data", type=Path)
    ap.add_argument("--previous", default="register-q3.csv")
    ap.add_argument("--current", default="register-q4.csv")
    ap.add_argument("--events", default="events.csv")
    a = ap.parse_args()
    prev = {r["risk_id"]: r for r in read(a.data / a.previous)}
    cur = {r["risk_id"]: r for r in read(a.data / a.current)}
    kris = read(a.data / "kris.csv")
    events = read(a.data / a.events)
    appetite = {r["category"]: int(r["max_residual_score"]) for r in read(a.data / "risk-appetite.csv")}
    actions: list[str] = []

    def res(r: dict[str, str]) -> int:
        return int(r["residual_likelihood"]) * int(r["residual_impact"])

    print("## 1. Register movement (residual score)\n")
    print("| Risk | Title | Owner | Q3 | Q4 | Trend | Status |")
    print("|---|---|---|---|---|---|---|")
    for rid in sorted(set(prev) | set(cur)):
        p, c = prev.get(rid), cur.get(rid)
        if c is None:
            print(f"| {rid} | {p['title']} | {p['owner']} | {res(p)} | — | removed | — |")
            actions.append(f"{rid}: deleted from the register — risks are closed with evidence, never deleted")
            continue
        q3 = str(res(p)) if p else "new"
        trend = "new" if not p else "↑" if res(c) > res(p) else "↓" if res(c) < res(p) else "→"
        print(f"| {rid} | {c['title']} | {c['owner'] or '**none**'} | {q3} | {res(c)} | {trend} | {c['status']} |")
        if not c["owner"]:
            actions.append(f"{rid}: no owner in the current register — assign an accountable stakeholder")
        if c["status"] == "closed" and not c.get("closure_evidence"):
            actions.append(f"{rid}: closed without closure evidence — reopen or attach evidence")
        if c["status"] != "closed" and res(c) > appetite.get(c["category"], 25):
            actions.append(f"{rid}: residual {res(c)} above {c['category']} appetite "
                           f"{appetite[c['category']]} — Executive Committee decision needed")

    print("\n## 2. Key risk indicators\n")
    print("| KRI | Indicator | Risk | Q3 | Q4 | Status |")
    print("|---|---|---|---|---|---|")
    for k in kris:
        q3, q4 = float(k["q3_value"]), float(k["q4_value"])
        status = rag(k, q4)
        print(f"| {k['kri_id']} | {k['name']} | {k['risk_id']} | {q3:g} | {q4:g} | {status} |")
        r_prev, r_cur = prev.get(k["risk_id"]), cur.get(k["risk_id"])
        if status == "RED" and r_cur and r_prev and res(r_cur) <= res(r_prev):
            actions.append(f"{k['risk_id']}: KRI {k['kri_id']} is RED but the residual score did not rise — re-assess")
        if status == "RED" and not r_cur:
            actions.append(f"{k['kri_id']}: RED indicator linked to unknown risk {k['risk_id']}")

    print("\n## 3. Events this quarter\n")
    for e in events:
        rid = e["risk_id"]
        link = rid if rid else "**no risk linked**"
        print(f"- {e['date']} {e['type']}: {e['description']} → {link}")
        if not rid:
            actions.append(f"Event {e['date']} '{e['description']}' matches no registered risk — add a new risk")
        elif rid in cur and int(cur[rid]["likelihood"]) <= 2 and e["type"] == "incident":
            actions.append(f"{rid}: an incident occurred although likelihood is rated {cur[rid]['likelihood']} — "
                           "re-assess likelihood")

    print("\n## 4. Actions and decisions for management\n")
    for i, act in enumerate(actions, 1):
        print(f"{i}. {act}")
    print(f"\n_{len(actions)} action(s)_")
    return 1 if actions else 0


if __name__ == "__main__":
    sys.exit(main())
