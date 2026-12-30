#!/usr/bin/env python3
"""Lab 04-14: detection-as-code test runner — every rule must fire on its positive sample and stay quiet on negatives.

  detection_ci.py --content configs/final --samples <dir> [--tests data/tests.csv]
Runs Suricata offline (-r) per pcap with <content>/lab.rules and <content>/suricata-ci.yaml, and YARA with
<content>/lab.yar per text sample. Exit code 1 if any test fails (use it as a CI gate before rules reach the SIEM/EDR).
"""
import argparse
import csv
import json
import os
import shutil
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))


def suricata(content, pcap):
    with tempfile.TemporaryDirectory() as d:
        subprocess.run([shutil.which("suricata") or "suricata", "-c", os.path.join(content, "suricata-ci.yaml"),
                        "-S", os.path.join(content, "lab.rules"), "-r", pcap, "-l", d, "-k", "none"],
                       check=True, capture_output=True)
        eve = os.path.join(d, "eve.json")
        if not os.path.exists(eve):
            return set()
        return {str(json.loads(x)["alert"]["signature_id"]) for x in open(eve, encoding="utf-8") if x.strip()}


def yara(content, sample):
    r = subprocess.run([shutil.which("yara") or "yara", "-w", os.path.join(content, "lab.yar"), sample],
                       check=True, capture_output=True, text=True)
    return {line.split()[0] for line in r.stdout.splitlines() if line.strip()}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--content", required=True)
    ap.add_argument("--samples", required=True)
    ap.add_argument("--tests", default=os.path.join(HERE, "..", "data", "tests.csv"))
    a = ap.parse_args()
    fails = 0
    for t in csv.DictReader(open(a.tests, encoding="utf-8")):
        sample = os.path.join(a.samples, t["sample"])
        hits = suricata(a.content, sample) if t["engine"] == "suricata" else yara(a.content, sample)
        if t["expect"] == "none":
            ok, detail = not hits, f"hits={','.join(sorted(hits)) or '-'} (false positive)" if hits else "quiet"
        else:
            ok = t["expect"] in hits
            detail = f"hits={','.join(sorted(hits)) or '-'}" + ("" if ok else f" (missed {t['expect']})")
        fails += not ok
        print(f"{'PASS' if ok else 'FAIL'}  {t['case']:12} {t['engine']:8} {t['type']:8} {detail}")
    print(f"{fails} failing test(s)")
    sys.exit(1 if fails else 0)


if __name__ == "__main__":
    main()
