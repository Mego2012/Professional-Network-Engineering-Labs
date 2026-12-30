#!/usr/bin/env python3
"""Lab 04-07: evaluate endpoint posture reports and produce RADIUS Change-of-Authorization (CoA) commands.

  posture_eval.py data/posture-reports.json [--posture-file posture.db] [--secret-env COA_SECRET]
Policy: AV running with signatures <= 3 days, disk encrypted, host firewall on, patched within 30 days, and enrolled
in MDM/endpoint management. Non-compliant devices are written as 'noncompliant' to the FreeRADIUS posture file and
re-authenticated with a CoA so they land in VLAN 30. The CoA shared secret is read from an environment variable.
"""
import argparse
import json
import os

RULES = [
    ("antivirus running", lambda r: r["av_running"]),
    ("AV signatures <= 3 days", lambda r: r["av_sig_age_days"] is not None and r["av_sig_age_days"] <= 3),
    ("disk encrypted", lambda r: r["disk_encrypted"]),
    ("host firewall on", lambda r: r["firewall_on"]),
    ("patched within 30 days", lambda r: r["last_patch_days"] <= 30),
    ("managed (MDM/endpoint agent)", lambda r: r["mdm_enrolled"]),
]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("reports")
    ap.add_argument("--posture-file", default="posture.db")
    ap.add_argument("--secret-env", default="COA_SECRET")
    a = ap.parse_args()
    reports = json.load(open(a.reports, encoding="utf-8"))
    lines = []
    for r in reports:
        failed = [name for name, test in RULES if not test(r)]
        state = "noncompliant" if failed else "compliant"
        lines.append(f'{r["mac"].replace(":", "-").upper()}\t{state}')
        print(f'{r["device"]:24} {r["user"]:12} {state.upper():12} {"; ".join(failed) or "all checks passed"}')
        if failed:
            mac = r["mac"].replace(":", "-").upper()   # Calling-Station-Id format used by IOS
            print(f'   CoA: echo "Calling-Station-Id={mac},Cisco-AVPair=\\"subscriber:command=reauthenticate\\"" | '
                  f'radclient -x {r["switch"]}:3799 coa "${a.secret_env}"')
    with open(a.posture_file, "w", encoding="utf-8") as fh:
        fh.write("\n".join(lines) + "\n")
    print(f"posture states written to {a.posture_file} ({os.path.getsize(a.posture_file)} bytes)")


if __name__ == "__main__":
    main()
