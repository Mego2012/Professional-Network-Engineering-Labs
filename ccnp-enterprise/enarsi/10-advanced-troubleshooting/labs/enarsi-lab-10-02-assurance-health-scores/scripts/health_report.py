#!/usr/bin/env python3
"""Recompute Assurance-style health scores from exported JSON and say which KPI sets each score.

Model used in this lab (module 10 README, "Assurance-driven troubleshooting"):
  device health   = lowest KPI sub-score; Unreachable or no KPI data -> no health
  bands           = 8-10 Good, 4-7 Fair, 1-3 Poor
  network health  = Good devices / devices that have a score (percent)
  client health   = onboarding score; once onboarded (>= 8) the lower of onboarding and connectivity
  site client health = Good clients / all clients (percent)

Usage
  python3 health_report.py ../data
  python3 health_report.py ../data --json
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

CLI_FOR_KPI = {
    "cpuHealth": "show processes cpu sorted 5sec | exclude 0.00%",
    "memoryHealth": "show processes memory sorted ; show memory statistics",
    "interfaceLinkErrHealth": "show interfaces counters errors ; show interfaces | include line protocol|errors|CRC",
    "interDeviceLinkAvailHealth": "show cdp neighbors ; show ip interface brief",
    "freeTimerScore": "(WLC) show processes cpu platform sorted",
    "packetPoolHealth": "(WLC) show platform software status control-processor brief",
    "reachability": "From the appliance: ping, SNMP and SSH to the management IP; on the device: show snmp, show ip ssh, ACLs",
}


def band(score: int | None) -> str:
    if not score:
        return "No health"
    if score >= 8:
        return "Good"
    return "Fair" if score >= 4 else "Poor"


def load(path: Path) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))


def device_rows(devices: list[dict]) -> list[dict]:
    rows = []
    for dev in devices:
        kpis = {k: v for k, v in (dev.get("kpi") or {}).items() if v is not None}
        if dev.get("reachabilityHealth") != "Reachable" or not kpis:
            score, driver = None, "reachability"
        else:
            driver = min(kpis, key=kpis.get)
            score = kpis[driver]
        rows.append({
            "name": dev["name"], "site": dev.get("location", "?"), "score": score, "band": band(score),
            "reported": dev.get("overallHealth"), "driver": driver if band(score) != "Good" else "-",
            "cli": CLI_FOR_KPI.get(driver, "") if band(score) != "Good" else "",
        })
    return rows


def client_score(c: dict) -> int:
    if c["onboarding"] < 8 or c.get("connectivity") is None:
        return c["onboarding"]
    return min(c["onboarding"], c["connectivity"])


def analyse(data: Path) -> dict:
    rows = device_rows(load(data / "device-health.json")["response"])
    scored = [r for r in rows if r["score"] is not None]
    good = sum(1 for r in scored if r["band"] == "Good")
    reported = load(data / "network-health.json")["response"][0]["healthScore"]
    sites: dict[str, list[int]] = {}
    failures = []
    for c in load(data / "client-health.json")["clients"]:
        sites.setdefault(c["site"], []).append(client_score(c))
        if c.get("failure"):
            failures.append(f'{c["mac"]} ({c["site"]}): {c["failure"]}')
    client = {s: round(100 * sum(1 for v in vals if v >= 8) / len(vals)) for s, vals in sites.items()}
    issues = sorted(load(data / "issues.json")["response"], key=lambda i: i["priority"])
    return {
        "devices": rows,
        "network_health": {"computed": round(100 * good / len(scored)) if scored else 0, "reported": reported,
                           "good": good, "scored": len(scored), "no_health": len(rows) - len(scored)},
        "client_health_by_site": client,
        "onboarding_failures": failures,
        "issues": [f'{i["priority"]} {i["deviceName"]}: {i["name"]}' for i in issues],
    }


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("data", type=Path, help="directory with the exported JSON files")
    ap.add_argument("--json", action="store_true", help="print the analysis as JSON")
    args = ap.parse_args()
    try:
        result = analyse(args.data)
    except (OSError, KeyError, ValueError) as exc:
        print(f"error: {exc}", file=sys.stderr)
        return 1
    if args.json:
        print(json.dumps(result, indent=2))
        return 0
    print(f'{"Device":10} {"Site":22} {"Score":>5} {"Band":10} {"Driver KPI":28} Confirm on the CLI')
    for r in result["devices"]:
        score = "-" if r["score"] is None else r["score"]
        print(f'{r["name"]:10} {r["site"]:22} {score:>5} {r["band"]:10} {r["driver"]:28} {r["cli"]}')
    nh = result["network_health"]
    print(f'\nNetwork health: computed {nh["computed"]}% ({nh["good"]}/{nh["scored"]} Good, '
          f'{nh["no_health"]} without health) - reported {nh["reported"]}%')
    print("Client health by site: " + ", ".join(f"{s} {v}%" for s, v in result["client_health_by_site"].items()))
    for f in result["onboarding_failures"]:
        print(f"  onboarding failure: {f}")
    print("Open issues (by priority):")
    for i in result["issues"]:
        print(f"  {i}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
