#!/usr/bin/env python3
"""Lab 04-11: joiner / mover / leaver reconciliation from the HR feed (source of truth) to the directory.

  jml_sync.py data/hr-feed.csv data/directory.csv configs/final/role-model.json [--today 2026-12-30] [--stale 90]
Prints the actions a provisioning job would take (dry run): create joiners, adjust movers to their role (remove old
access - no privilege creep), disable leavers, flag orphan/unowned accounts, stale accounts and separation-of-duties
conflicts. Guardrails stop the run if it would disable too many accounts (e.g. a truncated HR file).
"""
import argparse
import csv
import json
import sys
from datetime import date


def expected_groups(model, person):
    g = set(model["birthright"]) | set(model["department"].get(person["department"], []))
    return g | set(model["title"].get(person["title"], []))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("hr")
    ap.add_argument("directory")
    ap.add_argument("model")
    ap.add_argument("--today", default=date.today().isoformat())
    ap.add_argument("--stale", type=int, default=90)
    a = ap.parse_args()
    today = date.fromisoformat(a.today)
    model = json.load(open(a.model, encoding="utf-8"))
    hr = {r["username"]: r for r in csv.DictReader(open(a.hr, encoding="utf-8"))}
    ad = {r["username"]: r for r in csv.DictReader(open(a.directory, encoding="utf-8"))}
    actions, disables, removals = [], 0, 0
    for user, p in hr.items():
        want = expected_groups(model, p)
        if p["status"] == "terminated":
            if user in ad and ad[user]["enabled"] == "yes":
                actions.append(f"LEAVER  disable {user}, revoke sessions/tokens, remove groups, transfer data to {p['manager']}")
                disables += 1
            continue
        if user not in ad:
            actions.append(f"JOINER  create {user} ({p['department']}/{p['title']}) groups={','.join(sorted(want))} "
                           "- temporary password delivered out of band, MFA enrolment required")
            continue
        have = set(ad[user]["groups"].split(";"))
        add, remove = want - have, have - want
        if ad[user]["department"] != p["department"]:
            actions.append(f"MOVER   {user}: {ad[user]['department']} -> {p['department']}")
        if add:
            actions.append(f"ROLE    {user}: add {','.join(sorted(add))}")
        if remove:
            actions.append(f"ROLE    {user}: remove {','.join(sorted(remove))} (not in role - privilege creep)")
            removals += len(remove)
    for user, r in ad.items():
        if user in hr:
            continue
        owner = model["service_accounts"].get(user)
        if owner:
            actions.append(f"SERVICE {user}: owner {owner['owner']} ({owner['purpose']}) - review interactive logon rights")
        else:
            actions.append(f"ORPHAN  {user}: no HR record and no owner - disable and investigate")
            disables += 1
        if (today - date.fromisoformat(r["last_logon"])).days > a.stale:
            actions.append(f"STALE   {user}: last logon {r['last_logon']}")
    for user, r in ad.items():
        have = set(r["groups"].split(";"))
        for x, y in model["sod_conflicts"]:
            if x in have and y in have:
                actions.append(f"SOD     {user} holds both {x} and {y} - conflicting duties")
    g = model["guardrails"]
    if disables > g["max_disable_per_run"] or removals > g["max_group_removals_per_run"]:
        print(f"GUARDRAIL: {disables} disables / {removals} removals exceed limits {g} - nothing applied, page the IAM owner")
        sys.exit(2)
    for line in actions:
        print(line)
    print(f"summary: {len(actions)} actions, {disables} disables, {removals} group removals (dry run)")


if __name__ == "__main__":
    main()
