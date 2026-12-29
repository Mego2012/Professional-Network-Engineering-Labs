#!/usr/bin/env python3
"""Lab 05-10: audit a multi-source incident case and the draft report written from it.

  1. evidence  re-hash every source against evidence-manifest.csv; flag files without custody records
  2. timeline  normalise five sources (local time without offset, UTC, +01:00, epoch) into one UTC timeline
  3. facts     first adversary activity, patient zero (first internal host touched), detection, metrics,
               DFARS 252.204-7012 rapid-report deadline (72 h from discovery)
  4. claims    compare the draft report's checkable claims with the computed facts

Kill-chain mapping, Diamond completeness, stakeholders and lessons learned are left to the analyst.
Standard library only.
  python3 scripts/case_audit.py data/case --fw-offset=-06:00   (use "=" because the value starts with "-")
"""
from __future__ import annotations

import argparse
import csv
import hashlib
import json
import re
from datetime import datetime, timedelta, timezone
from pathlib import Path

INTERNAL = re.compile(r"^172\.20\.")
HOSTS = {"172.20.40.20": "rp01", "172.20.41.61": "ws-0161"}   # from the CMDB extract in the README


def iso(dt: datetime) -> str:
    return dt.astimezone(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def evidence(case: Path) -> dict[str, str]:
    status = {}
    with (case / "evidence-manifest.csv").open(newline="", encoding="utf-8") as fh:
        manifest = {r["file"]: r for r in csv.DictReader(fh)}
    print("== 1. Evidence integrity and custody ==")
    for f in sorted((case / "sources").iterdir()):
        rec = manifest.get(f.name)
        if rec is None:
            status[f.name] = "NO CUSTODY RECORD"
        else:
            ok = hashlib.sha256(f.read_bytes()).hexdigest() == rec["sha256"]
            status[f.name] = f"ok ({rec['custody_ref']})" if ok else f"HASH MISMATCH ({rec['custody_ref']})"
        print(f"  {f.name:<20} {status[f.name]}")
    return status


def timeline(case: Path, fw_offset: str) -> list[tuple[datetime, str, str]]:
    src = case / "sources"
    tz = timezone(timedelta(hours=int(fw_offset[:3]), minutes=int(fw_offset[0] + fw_offset[4:])))
    ev = []
    for line in (src / "fw-edge.log").read_text(encoding="utf-8").splitlines():
        if line and not line.startswith("#"):
            d, t, rest = line.split(" ", 2)
            ev.append((datetime.fromisoformat(f"{d}T{t}").replace(tzinfo=tz), "firewall", " ".join(rest.split())))
    for line in (src / "web-rp01.log").read_text(encoding="utf-8").splitlines():
        if line and not line.startswith("#"):
            t, rest = line.split(" ", 1)
            ev.append((datetime.fromisoformat(t.replace("Z", "+00:00")), "web rp01", rest))
    for line in (src / "edr.jsonl").read_text(encoding="utf-8").splitlines():
        if line.strip():
            j = json.loads(line)
            ev.append((datetime.fromisoformat(j["ts"]), f"edr {j['host']}", j.get("cmd") or j.get("rule", "")))
    with (src / "winsec-ws0161.csv").open(encoding="utf-8") as fh:
        for r in csv.DictReader(line for line in fh if not line.startswith("#")):
            ev.append((datetime.fromisoformat(r["time_utc"].replace("Z", "+00:00")), "winsec ws-0161",
                       f"{r['event_id']} {r['account']} {r['detail']}"))
    for line in (src / "proxy.log").read_text(encoding="utf-8").splitlines():
        if line and not line.startswith("#"):
            epoch, rest = line.split(" ", 1)
            ev.append((datetime.fromtimestamp(int(epoch), tz=timezone.utc), "proxy", rest))
    ev.sort(key=lambda e: e[0])
    print("\n== 2. Normalised timeline (UTC) ==")
    for t, s, text in ev:
        print(f"  {iso(t)}  {s:<15} {text[:92]}")
    return ev


def facts(case: Path, ev: list) -> dict:
    with (case / "ir-milestones.csv").open(newline="", encoding="utf-8") as fh:
        ms = {r["milestone"]: datetime.fromisoformat(r["time_utc"].replace("Z", "+00:00")) for r in csv.DictReader(fh)}
    adversary = [e for e in ev if "203.0.113.140" in e[2]]
    first = adversary[0][0]
    touched = []
    for _t, _s, text in adversary:
        for ip, name in HOSTS.items():
            if (ip in text or name in _s) and name not in touched:
                touched.append(name)
    f = {"first_malicious_activity_utc": iso(first), "patient_zero": touched[0] if touched else "?",
         "detected_utc": iso(ms["detected"]), "contained_utc": iso(ms["contained"]),
         "dfars_cmmc_report_due_utc": iso(ms["detected"] + timedelta(hours=72))}
    print("\n== 3. Computed facts ==")
    for k, v in f.items():
        print(f"  {k:<30} {v}")
    print(f"  {'time to detect':<30} {ms['detected'] - first}")
    print(f"  {'time to respond':<30} {ms['responded'] - ms['detected']}")
    print(f"  {'time to contain':<30} {ms['contained'] - ms['detected']}  (milestone note: check every affected host)")
    print(f"  {'time to control':<30} {ms['controlled'] - ms['detected']}")
    return f


def claims(case: Path, f: dict, ev_status: dict) -> None:
    draft = json.loads((case / "draft-report.json").read_text(encoding="utf-8"))
    print("\n== 4. Draft report claims vs computed facts ==")
    for key, value in f.items():
        verdict = "ok" if draft.get(key) == value else f"WRONG (draft: {draft.get(key)})"
        print(f"  {key:<30} {verdict}")
    d, c = draft["detected_utc"], draft["contained_utc"]
    if c < d:
        print(f"  sanity                         draft says contained ({c}) before detected ({d})")
    for item in draft["key_evidence"]:
        print(f"  key evidence {item:<17} {ev_status.get(item, 'not in case folder')}")


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("case", type=Path)
    ap.add_argument("--fw-offset", default="+00:00", help="UTC offset of the firewall clock, e.g. -06:00")
    a = ap.parse_args()
    status = evidence(a.case)
    ev = timeline(a.case, a.fw_offset)
    claims(a.case, facts(a.case, ev), status)


if __name__ == "__main__":
    main()
