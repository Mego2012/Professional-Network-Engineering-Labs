#!/usr/bin/env python3
"""Lab 04-12: build an incident timeline from Windows/Sysmon-style JSON events and tag ATT&CK-style stages.

  timeline.py logs/events.jsonl
"""
import json
import sys

TAGS = [
    (lambda e: e["EventID"] == "4624" and e.get("LogonType") == "10" and not e.get("IpAddress", "").startswith("10."),
     "initial access: external RDP logon"),
    (lambda e: "whoami" in e.get("CommandLine", ""), "discovery"),
    (lambda e: "-dump" in e.get("CommandLine", ""), "credential access / AD discovery"),
    (lambda e: e["EventID"] == "7045" and "PSEXESVC" in e.get("ServiceName", ""), "lateral movement (PsExec service)"),
    (lambda e: e["EventID"] == "4624" and e.get("LogonType") == "3", "lateral movement (network logon)"),
    (lambda e: "rclone" in e.get("Image", "") or e.get("DestinationPort") == "443" and e["EventID"] == "3", "exfiltration"),
    (lambda e: "delete shadows" in e.get("CommandLine", "") or "delete catalog" in e.get("CommandLine", ""),
     "inhibit recovery"),
    (lambda e: e["EventID"] == "1102", "defense evasion: log cleared"),
    (lambda e: e["EventID"] == "1104", "log full (missing data!)"),
    (lambda e: "locker" in e.get("Image", "") or e.get("TargetFilename", "").endswith(".locked"), "impact: encryption"),
    (lambda e: "README_RESTORE" in e.get("TargetFilename", ""), "impact: ransom note"),
]


def main():
    events = [json.loads(x) for x in open(sys.argv[1], encoding="utf-8") if x.strip()]
    for e in sorted(events, key=lambda e: e["ts"]):
        tag = next((t for f, t in TAGS if f(e)), "")
        if e["EventID"] == "3":
            e["CommandLine"] = f'{e["Image"].rsplit(chr(92), 1)[-1]} -> {e["DestinationIp"]}:{e["DestinationPort"]}'
        detail = e.get("CommandLine") or e.get("TargetFilename") or e.get("ServiceName") or e.get("Message") or \
            f"{e.get('TargetUserName', '')} from {e.get('IpAddress', '')}{e.get('DestinationIp', '')}"
        print(f"{e['ts'][11:19]}  {e['host']:9} {e['EventID']:>4}  {tag:36} {detail}")


if __name__ == "__main__":
    main()
