#!/usr/bin/env python3
"""Summarise an OpenSCAP XCCDF results file into a posture verdict (lab 05-06).

Mandatory rules (Corp endpoint standard, lab values) must all pass for "Compliant"; otherwise "NonCompliant".
The overall score is reported but does not decide posture - mandatory requirements do, like ISE posture requirements.
Usage: python3 summarize_xccdf.py results.xml [--mandatory-file mandatory-rules.txt]
"""
from __future__ import annotations

import argparse
import sys
import xml.etree.ElementTree as ET  # noqa: S405 - parses a local results file produced by oscap on a lab host

NS = {"x": "http://checklists.nist.gov/xccdf/1.2"}


def results(path: str) -> tuple[dict[str, str], float | None]:
    root = ET.parse(path).getroot()  # noqa: S314 - trusted local file
    test = root if root.tag.endswith("TestResult") else root.find(".//x:TestResult", NS)
    if test is None:
        raise ValueError("no TestResult element")
    rr = {e.get("idref"): e.findtext("x:result", default="", namespaces=NS) for e in test.findall("x:rule-result", NS)}
    score_el = test.find("x:score", NS)
    return rr, (float(score_el.text) if score_el is not None and score_el.text else None)


def verdict(rr: dict[str, str], mandatory: list[str]) -> tuple[str, list[str]]:
    failed = [r for r in mandatory if rr.get(r) != "pass"]
    return ("Compliant" if not failed else "NonCompliant"), failed


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("results")
    ap.add_argument("--mandatory-file")
    a = ap.parse_args()
    rr, score = results(a.results)
    mandatory = [ln.strip() for ln in open(a.mandatory_file, encoding="utf-8")
                 if ln.strip() and not ln.startswith("#")] if a.mandatory_file else []
    counts: dict[str, int] = {}
    for res in rr.values():
        counts[res] = counts.get(res, 0) + 1
    print(f"rules evaluated: {len(rr)}  " + "  ".join(f"{k}={v}" for k, v in sorted(counts.items())))
    print(f"score: {score}")
    status, failed = verdict(rr, mandatory)
    print(f"posture: {status}")
    for r in failed:
        print(f"  mandatory failed: {r} ({rr.get(r, 'not evaluated')})")
    return 0 if status == "Compliant" else 2


if __name__ == "__main__":
    sys.exit(main())
