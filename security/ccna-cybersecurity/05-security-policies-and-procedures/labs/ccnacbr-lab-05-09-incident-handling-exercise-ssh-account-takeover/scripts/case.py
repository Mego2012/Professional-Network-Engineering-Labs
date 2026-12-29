#!/usr/bin/env python3
"""Lab 05-09: a minimal incident case journal that enforces the NIST SP 800-61 / 800-86 discipline.

Every entry is stored with a UTC timestamp in <case>.json. `report` prints the timeline per phase,
the evidence register, stakeholder notifications, the Kill Chain / Diamond classification and the
SOC metrics, and lists process gaps (QA findings). Standard library only.

  python3 case.py --case IR-2026-040.json open "SSH account takeover on srv01" --data-class pii
  python3 case.py --case IR-2026-040.json milestone first_malicious_activity --at 2026-12-28T09:02:10Z
  python3 case.py --case IR-2026-040.json log detection_and_analysis "Wazuh rule 5712 brute force from 172.20.99.66"
  python3 case.py --case IR-2026-040.json evidence /cases/IR-2026-040/auth.log --volatile no
  python3 case.py --case IR-2026-040.json notify privacy-officer "PII share accessed"
  python3 case.py --case IR-2026-040.json classify E3 installation infrastructure "authorized_keys added"
  python3 case.py --case IR-2026-040.json report
"""
from __future__ import annotations

import argparse
import hashlib
import json
import sys
from datetime import datetime, timezone
from pathlib import Path

PHASES = ["preparation", "detection_and_analysis", "containment_eradication_recovery", "post_incident"]
MILESTONES = ["first_malicious_activity", "detected", "responded", "contained", "controlled", "closed"]
KILL_CHAIN = ["reconnaissance", "weaponization", "delivery", "exploitation", "installation",
              "command-and-control", "actions-on-objectives"]
VERTICES = ["adversary", "capability", "infrastructure", "victim"]
# stakeholders the lab IR plan requires per data class (see lab 05-04 RACI)
REQUIRED_NOTIFY = {"none": ["ir-lead", "system-owner"],
                   "pii": ["ir-lead", "system-owner", "privacy-officer", "legal"],
                   "phi": ["ir-lead", "system-owner", "privacy-officer", "legal"],
                   "pci": ["ir-lead", "system-owner", "legal", "acquirer"]}


def now() -> str:
    return datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def at_or_now(value: str | None) -> str:
    if value:
        datetime.fromisoformat(value.replace("Z", "+00:00"))      # validate
        return value
    return now()


def load(path: Path) -> dict:
    if not path.exists():
        sys.exit(f"case file {path} not found - run 'open' first")
    return json.loads(path.read_text(encoding="utf-8"))


def save(path: Path, case: dict) -> None:
    path.write_text(json.dumps(case, indent=1) + "\n", encoding="utf-8")


def hours(a: str, b: str) -> str:
    d = (datetime.fromisoformat(b.replace("Z", "+00:00")) - datetime.fromisoformat(a.replace("Z", "+00:00")))
    m = d.total_seconds() / 60
    return f"{m / 60:.2f} h" if m >= 60 else f"{m:.0f} min"


def cmd_open(a, path: Path) -> None:
    if path.exists():
        sys.exit(f"{path} exists")
    save(path, {"id": path.stem, "title": a.title, "data_class": a.data_class, "opened": at_or_now(a.at),
                "entries": [], "milestones": {}, "evidence": [], "notified": [], "classification": []})
    print(f"opened {path.stem}")


def cmd_log(a, path: Path) -> None:
    case = load(path)
    case["entries"].append({"time": at_or_now(a.at), "phase": a.phase, "text": a.text})
    save(path, case)


def cmd_milestone(a, path: Path) -> None:
    case = load(path)
    case["milestones"][a.name] = at_or_now(a.at)
    save(path, case)


def cmd_evidence(a, path: Path) -> None:
    case = load(path)
    f = Path(a.file)
    digest = hashlib.sha256(f.read_bytes()).hexdigest()
    case["evidence"].append({"time": at_or_now(a.at), "file": str(f), "sha256": digest,
                             "volatile": a.volatile == "yes", "collector": a.collector})
    save(path, case)
    print(f"{f.name} sha256 {digest}")


def cmd_notify(a, path: Path) -> None:
    case = load(path)
    case["notified"].append({"time": at_or_now(a.at), "stakeholder": a.stakeholder, "text": a.text})
    save(path, case)


def cmd_classify(a, path: Path) -> None:
    case = load(path)
    case["classification"].append({"event": a.event, "phase": a.phase, "vertex": a.vertex, "value": a.value})
    save(path, case)


def cmd_report(_a, path: Path) -> None:
    c = load(path)
    ms = c["milestones"]
    print(f"# {c['id']} - {c['title']}  (data class: {c['data_class']}, opened {c['opened']})")
    for phase in PHASES:
        rows = sorted((e for e in c["entries"] if e["phase"] == phase), key=lambda e: e["time"])
        print(f"\n## {phase}")
        for e in rows:
            print(f"  {e['time']}  {e['text']}")
    print("\n## evidence register")
    for e in sorted(c["evidence"], key=lambda e: e["time"]):
        print(f"  {e['time']}  {'VOLATILE ' if e['volatile'] else 'static   '} {Path(e['file']).name:<26} {e['sha256'][:16]}...  by {e['collector']}")
    print("\n## notifications")
    for n in c["notified"]:
        print(f"  {n['time']}  {n['stakeholder']:<16} {n['text']}")
    print("\n## kill chain / diamond")
    for k in sorted(c["classification"], key=lambda k: KILL_CHAIN.index(k["phase"])):
        print(f"  {k['event']:<4} {k['phase']:<22} {k['vertex']:<15} {k['value']}")
    print("\n## metrics")
    pairs = [("time to detect", "first_malicious_activity", "detected"), ("time to respond", "detected", "responded"),
             ("time to contain", "detected", "contained"), ("time to control", "detected", "controlled")]
    for label, a, b in pairs:
        print(f"  {label:<16} " + (hours(ms[a], ms[b]) if a in ms and b in ms else f"UNKNOWN (missing {a if a not in ms else b})"))
    print("\n## QA findings")
    qa = []
    for phase in PHASES[1:]:
        if not any(e["phase"] == phase for e in c["entries"]):
            qa.append(f"no journal entries for phase '{phase}'")
    qa += [f"milestone '{m}' not recorded" for m in MILESTONES if m not in ms]
    if "contained" in ms:
        late = [e for e in c["evidence"] if e["volatile"] and e["time"] > ms["contained"]]
        qa += [f"volatile evidence {Path(e['file']).name} collected after containment ({e['time']} > {ms['contained']})" for e in late]
    told = {n["stakeholder"] for n in c["notified"]}
    qa += [f"required stakeholder not notified: {s}" for s in REQUIRED_NOTIFY[c["data_class"]] if s not in told]
    order = [ms[m] for m in MILESTONES if m in ms]
    if order != sorted(order):
        qa.append("milestones out of chronological order (clock skew or typo?)")
    if not c["classification"]:
        qa.append("no Kill Chain / Diamond classification")
    print("\n".join(f"  - {q}" for q in qa) if qa else "  none - case complete")


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--case", type=Path, required=True)
    sub = ap.add_subparsers(dest="cmd", required=True)
    p = sub.add_parser("open")
    p.add_argument("title")
    p.add_argument("--data-class", choices=list(REQUIRED_NOTIFY), default="none")
    p = sub.add_parser("log")
    p.add_argument("phase", choices=PHASES)
    p.add_argument("text")
    p = sub.add_parser("milestone")
    p.add_argument("name", choices=MILESTONES)
    p = sub.add_parser("evidence")
    p.add_argument("file")
    p.add_argument("--volatile", choices=["yes", "no"], required=True)
    p.add_argument("--collector", default="analyst")
    p = sub.add_parser("notify")
    p.add_argument("stakeholder")
    p.add_argument("text")
    p = sub.add_parser("classify")
    p.add_argument("event")
    p.add_argument("phase", choices=KILL_CHAIN)
    p.add_argument("vertex", choices=VERTICES)
    p.add_argument("value")
    sub.add_parser("report")
    for sp in sub.choices.values():
        sp.add_argument("--at", help="UTC time (ISO 8601, ending in Z); default now")
    a = ap.parse_args()
    {"open": cmd_open, "log": cmd_log, "milestone": cmd_milestone, "evidence": cmd_evidence, "notify": cmd_notify,
     "classify": cmd_classify, "report": cmd_report}[a.cmd](a, a.case)


if __name__ == "__main__":
    main()
