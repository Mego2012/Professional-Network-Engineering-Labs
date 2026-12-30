#!/usr/bin/env python3
"""Lab 04-12: build a deterministic, harmless ransomware *simulation* case folder.

  make_case.py <outdir>
Creates outdir/share (documents; some replaced by random bytes with a .locked suffix - nothing is encrypted, no key
exists, nothing executes), outdir/backup (nightly copy + SHA-256 manifest), outdir/logs/events.jsonl (Sysmon/Windows
style events) and outdir/logs/fw.log. Everything is synthetic; addresses are RFC 1918 / RFC 5737.
"""
import hashlib
import json
import os
import random
import sys
from datetime import datetime, timedelta

rng = random.Random(412)  # noqa: S311 - synthetic data only
T0 = datetime(2026, 12, 28, 22, 0, 0)
DOCS = ["finance/q4-budget.txt", "finance/payroll-dec.txt", "hr/handbook.txt", "sales/pipeline.txt",
        "sales/pricing.txt", "it/network-diagram.txt", "it/runbook.txt", "projects/alpha/plan.txt"]
LOCKED = DOCS[:6]


def body(name):
    words = ["quarter", "budget", "customer", "network", "policy", "plan", "review", "update", "server", "team"]
    return (f"{name}\n" + " ".join(rng.choice(words) for _ in range(400)) + "\n").encode()


def main():
    out = sys.argv[1]
    manifest = []
    for d in DOCS:
        data = body(d)
        for root in ("share", "backup/2026-12-28"):
            p = os.path.join(out, root, d)
            os.makedirs(os.path.dirname(p), exist_ok=True)
            with open(p, "wb") as fh:
                fh.write(data)
        manifest.append(f"{hashlib.sha256(data).hexdigest()}  {d}")
    with open(os.path.join(out, "backup/2026-12-28/MANIFEST.sha256"), "w") as fh:
        fh.write("\n".join(manifest) + "\n")
    for d in LOCKED:
        p = os.path.join(out, "share", d)
        size = os.path.getsize(p)
        os.remove(p)
        with open(p + ".locked", "wb") as fh:
            fh.write(bytes(rng.getrandbits(8) for _ in range(size)))
    with open(os.path.join(out, "share", "README_RESTORE_FILES.txt"), "w") as fh:
        fh.write("LAB SIMULATION - your files are 'locked'. This note is part of a training exercise.\n"
                 "Contact: recovery@attacker.example (fictitious)\n")
    ev = [
        (0, "4624", "FILE01", {"LogonType": "10", "TargetUserName": "svc-backup", "IpAddress": "198.51.100.77"}),
        (3, "1", "FILE01", {"Image": "C:\\Windows\\System32\\whoami.exe", "CommandLine": "whoami /all", "User": "CORP\\svc-backup"}),
        (9, "1", "FILE01", {"Image": "C:\\Users\\Public\\ad.exe", "CommandLine": "ad.exe -dc 10.0.110.10 -dump", "User": "CORP\\svc-backup"}),
        (15, "4624", "SRV-APP01", {"LogonType": "3", "TargetUserName": "svc-backup", "IpAddress": "10.0.110.55"}),
        (16, "7045", "SRV-APP01", {"ServiceName": "PSEXESVC", "ImagePath": "%SystemRoot%\\PSEXESVC.exe"}),
        (41, "3", "FILE01", {"Image": "C:\\Users\\Public\\rclone.exe", "DestinationIp": "203.0.113.200", "DestinationPort": "443"}),
        (95, "1", "FILE01", {"Image": "C:\\Windows\\System32\\vssadmin.exe", "CommandLine": "vssadmin delete shadows /all /quiet", "User": "CORP\\svc-backup"}),
        (96, "1", "FILE01", {"Image": "C:\\Windows\\System32\\wbadmin.exe", "CommandLine": "wbadmin delete catalog -quiet", "User": "CORP\\svc-backup"}),
        (97, "1104", "FILE01", {"Message": "The security log is now full"}),
        (98, "1102", "FILE01", {"Message": "The audit log was cleared", "SubjectUserName": "svc-backup"}),
        (100, "1", "FILE01", {"Image": "C:\\Users\\Public\\locker.exe", "CommandLine": "locker.exe --path D:\\Shares", "User": "CORP\\svc-backup"}),
        (101, "11", "FILE01", {"TargetFilename": "D:\\Shares\\finance\\q4-budget.txt.locked"}),
        (106, "11", "FILE01", {"TargetFilename": "D:\\Shares\\README_RESTORE_FILES.txt"}),
    ]
    os.makedirs(os.path.join(out, "logs"), exist_ok=True)
    with open(os.path.join(out, "logs/events.jsonl"), "w") as fh:
        for m, eid, host, data in ev:
            fh.write(json.dumps({"ts": (T0 + timedelta(minutes=m)).isoformat() + "Z", "host": host, "EventID": eid, **data}) + "\n")
    with open(os.path.join(out, "logs/fw.log"), "w") as fh:
        for i in range(30):
            t = T0 + timedelta(minutes=41 + i)
            fh.write(f"{t:%b %d %H:%M:%S} fw01 kernel: FWD-ALLOW IN=ens4.110 OUT=wan SRC=10.0.110.55 DST=203.0.113.200 "
                     f"PROTO=TCP DPT=443 LEN={1400 + rng.randint(0, 60)}\n")
    print(f"case created in {out}: {len(DOCS)} documents, {len(LOCKED)} locked, {len(ev)} events")


if __name__ == "__main__":
    main()
