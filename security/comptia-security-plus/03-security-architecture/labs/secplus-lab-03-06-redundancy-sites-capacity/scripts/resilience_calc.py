#!/usr/bin/env python3
"""Resilience calculations for Security+ lab 03-06: UPS bridging time, site choice per service, capacity forecast.

  resilience_calc.py <resilience.yaml>
"""
from __future__ import annotations

import math
import sys

import yaml


def main(path: str) -> int:
    d = yaml.safe_load(open(path, encoding="utf-8"))
    p = d["power"]
    need = p["generator_start_minutes"] + p["shutdown_minutes"]
    print(f"POWER  load {p['load_watts']} W, must bridge {need} min (generator start + graceful shutdown reserve)")
    for u in p["ups_options"]:
        minutes = u["wh"] * p["battery_derating"] / p["load_watts"] * 60
        print(f"   {u['name']:<22} {minutes:5.1f} min  {'OK' if minutes >= need else 'too short'}")

    print("\nSITES  cheapest site type that meets each service RTO")
    sites = sorted(d["sites"], key=lambda s: s["annual_cost"])
    for s in d["services"]:
        fit = next((x for x in sites if x["rto_hours"] <= s["rto_hours"]), None)
        name = fit["name"] if fit else "none - redesign (active-active)"
        print(f"   {s['name']:<10} RTO {s['rto_hours']:>4g} h -> {name}")

    c = d["capacity"]
    print("\nCAPACITY  nodes needed with N+1 and headroom")
    for m in (0, 3, 6, 9, 12):
        rps = c["web_rps_now"] * (1 + c["growth_per_month"]) ** m
        nodes = math.ceil(rps / (c["rps_per_node"] * (1 - c["headroom"]))) + 1
        flag = "" if nodes <= c["nodes_now"] else f"  <- add {nodes - c['nodes_now']} node(s) or enable autoscaling"
        print(f"   month {m:>2}: {rps:6.0f} rps -> {nodes} nodes{flag}")
    if c["staff_oncall"] < 3:
        print(f"\nPEOPLE  only {c['staff_oncall']} people can run the DR runbook - single point of failure in staffing")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1] if len(sys.argv) > 1 else "data/resilience.yaml"))
