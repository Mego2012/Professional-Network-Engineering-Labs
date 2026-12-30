#!/usr/bin/env python3
"""DNS activity -> Investigate -> decision -> destination list. Lab automation for SCOR 4.2/4.5.

Environment (never hard-code credentials):
  INV_API_BASE   Investigate API base URL from the Secure Access API reference (required)
  INV_API_TOKEN  Investigate API token (Bearer)
  SA_API_BASE / SA_API_KEY / SA_API_SECRET  Policies API (as in lab 04-01)
  BLOCK_LIST_ID  id of the destination list that receives "block" decisions

Usage: python3 triage_pipeline.py ../data/dns-activity-export.csv [--apply] [--today 2026-12-30]
Without --apply the script only reports (change-control friendly dry run).
"""
from __future__ import annotations

import argparse
import csv
import datetime as dt
import os
import sys
import time
from urllib.parse import quote

import requests

TIMEOUT = 15


def norm(domain: str) -> str:
    return domain.strip().lower().rstrip(".")


class Investigate:
    def __init__(self, base: str, token: str, session: requests.Session | None = None, max_retries: int = 3) -> None:
        self.base, self.token = base.rstrip("/"), token
        self.s = session or requests.Session()
        self.max_retries = max_retries

    def _get(self, path: str) -> dict:
        for attempt in range(self.max_retries + 1):
            r = self.s.get(f"{self.base}{path}", headers={"Authorization": f"Bearer {self.token}"}, timeout=TIMEOUT)
            if r.status_code == 429 and attempt < self.max_retries:  # rate limited: honour Retry-After
                time.sleep(min(float(r.headers.get("Retry-After", "1")), 10))
                continue
            r.raise_for_status()
            return r.json()
        raise RuntimeError("unreachable")

    def record(self, domain: str) -> dict:
        d = quote(domain, safe="")
        cat = self._get(f"/domains/categorization/{d}?showLabels")[domain]
        sec = self._get(f"/security/name/{d}")
        risk = self._get(f"/domains/risk-score/{d}")
        return {"status": cat["status"], "security_categories": cat.get("security_categories", []),
                "dga_score": sec.get("dga_score", 0.0), "securerank2": sec.get("securerank2", 0.0),
                "risk_score": risk.get("risk_score", 0)}


class Policies:
    def __init__(self, base: str, key: str, secret: str) -> None:
        self.base, self.key, self.secret = base.rstrip("/"), key, secret
        self.s = requests.Session()
        self._token: str | None = None

    def _token_get(self) -> str:
        if self._token is None:
            r = self.s.post(f"{self.base}/auth/v2/token", auth=(self.key, self.secret),
                            data={"grant_type": "client_credentials"}, timeout=TIMEOUT)
            r.raise_for_status()
            self._token = r.json()["access_token"]
        return self._token

    def add(self, list_id: int, domains: list[str], comment: str) -> dict:
        body = [{"destination": d, "comment": comment} for d in domains]
        r = self.s.post(f"{self.base}/policies/v2/destinationlists/{list_id}/destinations", json=body,
                        headers={"Authorization": f"Bearer {self._token_get()}"}, timeout=TIMEOUT)
        r.raise_for_status()
        return r.json()


def decide(rec: dict) -> str:
    """Lab decision rule (not a Cisco rule): verdict first, then corroborated prediction."""
    if rec["status"] == -1:
        return "already-known-bad"
    signals = sum([rec["risk_score"] >= 70, rec["dga_score"] <= -50, rec["securerank2"] <= -10])
    if signals >= 2:
        return "block"
    if rec["risk_score"] >= 40 or "Newly Seen Domains" in rec["security_categories"]:
        return "investigate"
    return "allow"


def load(path: str) -> dict[str, dict]:
    seen: dict[str, dict] = {}
    with open(path, newline="", encoding="utf-8") as fh:
        for row in csv.DictReader(fh):
            d = norm(row["domain"])
            entry = seen.setdefault(d, {"hits": 0, "identities": set(), "blocked": False})
            entry["hits"] += 1
            entry["identities"].add(row["identity"])
            entry["blocked"] |= row["action"] == "Blocked"
    return seen


def run(csv_path: str, inv: Investigate, pol: Policies | None, list_id: int | None, today: str) -> list[tuple]:
    rows = []
    to_block = []
    for domain, info in sorted(load(csv_path).items()):
        if info["blocked"]:
            rows.append((domain, "skip (already blocked)", info))
            continue
        decision = decide(inv.record(domain))
        rows.append((domain, decision, info))
        if decision == "block":
            to_block.append(domain)
    if to_block and pol is not None and list_id is not None:
        pol.add(list_id, to_block, f"triage_pipeline {today}")
    return rows


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("csv")
    ap.add_argument("--apply", action="store_true")
    ap.add_argument("--today", default=dt.date.today().isoformat())
    a = ap.parse_args()
    try:
        inv = Investigate(os.environ["INV_API_BASE"], os.environ["INV_API_TOKEN"])
    except KeyError as exc:
        raise SystemExit(f"missing environment variable {exc}") from exc
    pol, list_id = None, None
    if a.apply:
        pol = Policies(os.environ["SA_API_BASE"], os.environ["SA_API_KEY"], os.environ["SA_API_SECRET"])
        list_id = int(os.environ["BLOCK_LIST_ID"])
    for domain, decision, info in run(a.csv, inv, pol, list_id, a.today):
        who = ",".join(sorted(info["identities"]))
        print(f"{domain:<28} {decision:<22} hits={info['hits']:<3} identities={who}")
    print("applied to destination list" if a.apply else "dry run: nothing changed (use --apply)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
