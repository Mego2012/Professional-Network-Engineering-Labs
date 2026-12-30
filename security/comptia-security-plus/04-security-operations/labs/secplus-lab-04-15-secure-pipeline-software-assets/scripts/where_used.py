#!/usr/bin/env python3
"""Lab 04-15: 'where is this component running?' — join the SBOM inventory with deployments and advisories.

  where_used.py data/sbom-inventory.csv data/deployments.csv data/advisories.json
"""
import csv
import json
import sys


def ver(v):
    return tuple(int(x) for x in v.split("-")[0].split("."))


def main():
    sboms = list(csv.DictReader(open(sys.argv[1], encoding="utf-8")))
    deps = list(csv.DictReader(open(sys.argv[2], encoding="utf-8")))
    adv = json.load(open(sys.argv[3], encoding="utf-8"))["advisories"]
    for a in adv:
        hits = [s for s in sboms if s["component"] == a["package"] and ver(s["component_version"]) < ver(a["affected_below"])]
        print(f"{a['id']} {a['package']} < {a['affected_below']} (CVSS {a['cvss']}{', KEV' if a['kev'] else ''})")
        for s in hits:
            for d in deps:
                if d["application"] == s["application"] and d["version"] == s["version"]:
                    print(f"   {d['server']:11} {d['environment']:10} {s['application']} {s['version']} "
                          f"uses {s['component']} {s['component_version']} - owner {d['owner']}")
        if not hits:
            print("   not deployed anywhere")


if __name__ == "__main__":
    main()
