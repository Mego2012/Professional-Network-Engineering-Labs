#!/usr/bin/env python3
"""Recompute Catalyst Center-style health scores from exported JSON and check a learner's answers.

The scoring model is the one taught in this lab (see README section 8):
  device health  = lowest KPI score of the device (1-10); unreachable or no KPI data -> "No Health"
  bands          = 1-3 Poor, 4-7 Fair, 8-10 Good
  network health = Good devices / devices that have a score, as a percentage
  client health  = wired: onboarding score; wireless: onboarding, then the lower of onboarding and
                   connectivity once onboarded; site/overall = Good clients / all clients

Usage
  python3 cc_health.py report ../data
  python3 cc_health.py check ../data answers.yaml
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

GOOD, FAIR, POOR, NONE = "Good", "Fair", "Poor", "No Health"


def band(score: int | None) -> str:
    if not score:
        return NONE
    if score >= 8:
        return GOOD
    return FAIR if score >= 4 else POOR


def device_score(dev: dict) -> int | None:
    if dev.get("reachabilityHealth") != "Reachable":
        return None
    values = [v for v in (dev.get("kpi") or {}).values() if v is not None]
    return min(values) if values else None


def client_score(client: dict) -> int:
    onboarding = client["onboarding"]
    if client["type"] == "WIRED" or onboarding < 8 or client.get("connectivity") is None:
        return onboarding
    return min(onboarding, client["connectivity"])


def pct(good: int, total: int) -> int:
    return round(100 * good / total) if total else 0


def analyse(data_dir: Path) -> dict:
    devices = json.loads((data_dir / "device-health.json").read_text(encoding="utf-8"))["response"]
    clients = json.loads((data_dir / "client-health.json").read_text(encoding="utf-8"))["clients"]
    reported = json.loads((data_dir / "network-health.json").read_text(encoding="utf-8"))["response"][0]
    rows, counts = [], {GOOD: 0, FAIR: 0, POOR: 0, NONE: 0}
    for dev in devices:
        score = device_score(dev)
        counts[band(score)] += 1
        worst = None
        if score is not None:
            worst = min((k for k, v in dev["kpi"].items() if v is not None), key=lambda k: dev["kpi"][k])
        rows.append({"name": dev["name"], "score": score, "band": band(score), "worst_kpi": worst,
                     "reported": dev.get("overallHealth"), "matches_report": (score or 0) == dev.get("overallHealth")})
    scored = counts[GOOD] + counts[FAIR] + counts[POOR]
    sites: dict[str, list[int]] = {}
    for c in clients:
        sites.setdefault(c["site"], []).append(client_score(c))
    client_all = [s for scores in sites.values() for s in scores]
    return {
        "devices": rows,
        "network_health": pct(counts[GOOD], scored),
        "network_reported": reported["healthScore"],
        "counts": counts,
        "client_health": pct(sum(s >= 8 for s in client_all), len(client_all)),
        "client_health_by_site": {k: pct(sum(s >= 8 for s in v), len(v)) for k, v in sorted(sites.items())},
    }


def report(result: dict) -> None:
    print(f"{'Device':<10} {'Score':>5}  {'Band':<9} {'Worst KPI':<20} Reported")
    for r in result["devices"]:
        score = "-" if r["score"] is None else r["score"]
        flag = "" if r["matches_report"] else "  <-- differs from export"
        print(f"{r['name']:<10} {score:>5}  {r['band']:<9} {r['worst_kpi'] or '-':<20} {r['reported']}{flag}")
    c = result["counts"]
    print(f"\nNetwork health: {result['network_health']}% (export says {result['network_reported']}%) - "
          f"good {c[GOOD]}, fair {c[FAIR]}, poor {c[POOR]}, no health {c[NONE]}")
    print(f"Client health:  {result['client_health']}% overall")
    for site, value in result["client_health_by_site"].items():
        print(f"  {site:<24} {value}%")


def check(result: dict, answers_path: Path) -> int:
    import yaml  # PyYAML, only needed for the check

    answers = yaml.safe_load(answers_path.read_text(encoding="utf-8")) or {}
    expected = {
        "network_health_percent": result["network_health"],
        "client_health_percent": result["client_health"],
        "poor_devices": sorted(r["name"] for r in result["devices"] if r["band"] == POOR),
        "no_health_devices": sorted(r["name"] for r in result["devices"] if r["band"] == NONE),
        "br1_r1_limiting_kpi": next(r["worst_kpi"] for r in result["devices"] if r["name"] == "BR1-R1"),
        "branch1_client_health_percent": result["client_health_by_site"].get("Global/EMEA/Branch-1"),
    }
    failed = 0
    for key, want in expected.items():
        got = answers.get(key)
        if isinstance(want, list):
            got = sorted(got or [])
        ok = got == want
        failed += not ok
        print(f"[{'PASS' if ok else 'FAIL'}] {key}: {got!r}" + ("" if ok else "  (recheck the scoring rules)"))
    print(f"\n{len(expected) - failed}/{len(expected)} correct")
    return 1 if failed else 0


def main(argv: list[str] | None = None) -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = p.add_subparsers(dest="cmd", required=True)
    r = sub.add_parser("report")
    r.add_argument("data_dir", type=Path)
    c = sub.add_parser("check")
    c.add_argument("data_dir", type=Path)
    c.add_argument("answers", type=Path)
    args = p.parse_args(argv)
    result = analyse(args.data_dir)
    if args.cmd == "report":
        report(result)
        return 0
    return check(result, args.answers)


if __name__ == "__main__":
    sys.exit(main())
