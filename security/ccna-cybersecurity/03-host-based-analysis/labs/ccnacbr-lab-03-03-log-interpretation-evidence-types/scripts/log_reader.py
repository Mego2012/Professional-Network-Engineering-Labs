#!/usr/bin/env python3
"""Normalise the lab 03-03 logs into one explained UTC timeline.

Sources: Linux auth.log (WEB02 logs in UTC, year 2026 assumed), bash history (no timestamps), Windows Security events
(JSON lines), a SIEM alert, a SOAR playbook run, a host-firewall log and badge-access records.
Usage: python3 log_reader.py DATA_DIR [--host FS01|web02]
"""
from __future__ import annotations

import argparse
import csv
import json
import re
from datetime import datetime, timezone
from pathlib import Path

WIN = {4624: "logon success", 4625: "logon failure", 4672: "special privileges assigned to new logon",
       4688: "process created", 4720: "user account created", 4732: "member added to security-enabled local group",
       1102: "security audit log cleared"}
LOGON = {2: "interactive", 3: "network", 4: "batch", 5: "service", 7: "unlock", 10: "remote interactive (RDP)", 11: "cached"}
STATUS = {"0xC000006A": "bad password", "0xC0000064": "no such user", "0xC0000234": "account locked out", "0xC0000072": "account disabled"}


def auth(d: Path):
    for line in (d / "auth.log").read_text().splitlines():
        t = datetime.strptime("2026 " + line[:15], "%Y %b %d %H:%M:%S").replace(tzinfo=timezone.utc)
        msg = line.split(": ", 1)[1]
        if m := re.search(r"(Failed|Accepted) (password|publickey) for (invalid user )?(\S+) from (\S+)", msg):
            what = ("logon failure" if m[1] == "Failed" else "logon success") + f" ({m[2]}{', user does not exist' if m[3] else ''})"
            yield t, "auth.log", "web02", m[4], what, f"from {m[5]}"
        elif m := re.search(r"sudo:\s+(\S+) : .*USER=(\S+) ; COMMAND=(.*)", line):
            yield t, "auth.log", "web02", m[1], f"sudo as {m[2]}", m[3]
        elif "session" in msg:
            yield t, "auth.log", "web02", re.search(r"for user (\w+)", msg)[1], "ssh session " + ("opened" if "opened" in msg else "closed"), ""


def windows(d: Path):
    for line in (d / "win-security.jsonl").read_text().splitlines():
        e = json.loads(line)
        t = datetime.fromisoformat(e["TimeCreated"].replace("Z", "+00:00"))
        eid = e["EventID"]
        user = e.get("TargetUserName") if eid in (4624, 4625) else e.get("SubjectUserName")
        extra = []
        if "LogonType" in e:
            extra.append(f"type {e['LogonType']} {LOGON.get(e['LogonType'], '?')}")
        if "IpAddress" in e:
            extra.append(f"from {e['IpAddress']}")
        if "SubStatus" in e:
            extra.append(STATUS.get(e["SubStatus"], e["SubStatus"]))
        for k in ("PrivilegeList", "CommandLine", "MemberName"):
            if k in e:
                extra.append(f"{k}={e[k]}")
        if eid == 4720:
            extra.append(f"new account {e['TargetUserName']}")
        if eid == 4688:
            extra.append(f"parent={e['ParentProcessName'].rsplit(chr(92), 1)[-1]}")
        yield t, f"Security {eid}", e["Computer"].split(".")[0], user, WIN.get(eid, "?"), "; ".join(extra)


def others(d: Path):
    a = json.loads((d / "siem-alert.json").read_text())
    yield (datetime.fromisoformat(a["last_seen"].replace("Z", "+00:00")), "SIEM", a["host"].split(".")[0], a["user"],
           f"alert {a['severity']}: {a['rule']}", f"{a['alert_id']} src={a['source_ip']}")
    for line in (d / "soar-playbook.log").read_text().splitlines():
        t = datetime.fromisoformat(line[:20].replace("Z", "+00:00"))
        if "step=" in line or "status=completed" in line:
            yield t, "SOAR", "FS01", "-", "playbook " + line[21:].split(" ", 1)[0], line[21:].split(" ", 1)[1]
    for line in (d / "fw-ws-reception.log").read_text().splitlines():
        t = datetime.fromisoformat(line[:20].replace("Z", "+00:00"))
        yield t, "hostfw", "WS-RECEPTION", "-", "connection allowed", line[21:].split("hostfw ", 1)[1]
    for r in csv.DictReader(open(d / "badge-access.csv")):
        t = datetime.fromisoformat(r["time_utc"].replace("Z", "+00:00"))
        yield t, "badge", "HQ", r["badge_holder"], f"door {r['door']}", r["result"]


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("dir", type=Path)
    ap.add_argument("--host", help="only rows for this host (case-insensitive substring)")
    a = ap.parse_args()
    rows = sorted([*auth(a.dir), *windows(a.dir), *others(a.dir)], key=lambda r: r[0])
    for t, src, host, user, what, detail in rows:
        if a.host and a.host.lower() not in host.lower():
            continue
        print(f"{t:%m-%d %H:%M:%S} {src:15} {host:12} {str(user):16} {what:45} {detail}")
    hist = (a.dir / "ops.bash_history").read_text().splitlines()
    if not a.host or a.host.lower() in "web02":
        print(f"(no timestamps) bash_history ops: {' | '.join(hist)}")


if __name__ == "__main__":
    main()
