#!/usr/bin/env python3
"""Compute incident notification deadlines from a discovery time (labs 05-02, 05-05, 05-07).

Training aid only - NOT legal advice. Rules are simplified summaries; always confirm the current text
of each law/contract and involve legal counsel. Rules applied:
  GDPR   supervisory authority: without undue delay, where feasible within 72 h of awareness (Art. 33);
         data subjects: without undue delay if high risk (Art. 34) - no fixed hour count.
  HIPAA  individuals: without unreasonable delay, no later than 60 calendar days after discovery;
         HHS: within 60 days if >= 500 individuals, otherwise within 60 days after the end of the calendar year;
         media: within 60 days if > 500 residents of one state/jurisdiction.
  PCI    payment brands / acquirer: per brand rules and merchant agreement - the lab uses 24 h as a planning value.
  FISMA  CISA (US-CERT): within 1 hour of identification by the agency SOC (federal guideline).
  FERPA  no fixed federal breach-notification deadline; check state breach law and institutional policy.

Usage:
    python3 notify_deadlines.py --discovered 2026-12-20T14:30:00+00:00 --frameworks gdpr hipaa pci \
        --hipaa-individuals 1200 --hipaa-max-state 900
"""
from __future__ import annotations

import argparse
import sys
from datetime import datetime, timedelta, timezone

PCI_PLANNING_HOURS = 24


def deadlines(discovered: datetime, frameworks: list[str], hipaa_individuals: int = 0,
              hipaa_max_state: int = 0) -> list[tuple[str, str, str]]:
    out: list[tuple[str, str, str]] = []
    fw = {f.lower() for f in frameworks}
    if "gdpr" in fw:
        out.append(("GDPR", "Supervisory authority (Art. 33)", (discovered + timedelta(hours=72)).isoformat()))
        out.append(("GDPR", "Data subjects if high risk (Art. 34)", "without undue delay (no fixed time)"))
    if "hipaa" in fw:
        d60 = (discovered + timedelta(days=60)).isoformat()
        out.append(("HIPAA", "Affected individuals (no later than)", d60))
        if hipaa_individuals >= 500:
            out.append(("HIPAA", "HHS Secretary (>= 500 individuals)", d60))
        else:
            year_end = datetime(discovered.year, 12, 31, 23, 59, tzinfo=discovered.tzinfo)
            out.append(("HIPAA", "HHS Secretary (< 500, annual log)", (year_end + timedelta(days=60)).isoformat()))
        if hipaa_max_state > 500:
            out.append(("HIPAA", "Prominent media in the state (> 500 residents)", d60))
    if "pci" in fw:
        out.append(("PCI DSS", f"Acquirer and card brands (planning value {PCI_PLANNING_HOURS} h; check contract)",
                    (discovered + timedelta(hours=PCI_PLANNING_HOURS)).isoformat()))
    if "fisma" in fw:
        out.append(("FISMA", "CISA / US-CERT (1 h from identification)", (discovered + timedelta(hours=1)).isoformat()))
    if "ferpa" in fw:
        out.append(("FERPA", "No fixed federal deadline", "check state breach law and institutional policy; record the disclosure"))
    return out


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--discovered", required=True, help="ISO 8601 time with offset, e.g. 2026-12-20T14:30:00+00:00")
    ap.add_argument("--frameworks", nargs="+", required=True, choices=["gdpr", "hipaa", "pci", "fisma", "ferpa"])
    ap.add_argument("--hipaa-individuals", type=int, default=0)
    ap.add_argument("--hipaa-max-state", type=int, default=0, help="largest number of affected residents in one state")
    args = ap.parse_args(argv)
    discovered = datetime.fromisoformat(args.discovered)
    if discovered.tzinfo is None:
        ap.error("--discovered must include a UTC offset")
    discovered = discovered.astimezone(timezone.utc)
    print(f"Discovery (UTC): {discovered.isoformat()}   -- training aid, not legal advice")
    rows = deadlines(discovered, args.frameworks, args.hipaa_individuals, args.hipaa_max_state)
    for fw, who, when in sorted(rows, key=lambda r: r[2]):
        print(f"{fw:8} {who:62} {when}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
