#!/usr/bin/env python3
"""Rule-based triage of the lab 03-02 Windows and Linux snapshots.

Windows rules (process list + autoruns):
  W1 system binary name running from the wrong folder        W2 unexpected parent for a core process
  W3 second instance of a single-instance process            W4 unsigned autorun / service / task
  W5 script host with bypass or a temp-folder script          W6 WMI provider spawning a shell
Linux rules (ps, sockets, passwd, units, cron, SUID):
  L1 binary deleted from disk or running from /tmp, /dev/shm, /var/tmp   L2 web server user spawning a shell
  L3 UID 0 account other than root                            L4 listener on an unusual port
  L5 service unit or cron job pointing to temp folders or piping a download into a shell
  L6 SUID file in an unusual place
Usage: python3 os_triage.py DATA_DIR
"""
from __future__ import annotations

import csv
import re
import sys
from collections import Counter
from pathlib import Path

PARENT = {"smss.exe": {"System"}, "wininit.exe": {None}, "services.exe": {"wininit.exe"}, "lsass.exe": {"wininit.exe"},
          "svchost.exe": {"services.exe"}}
SINGLE = {"lsass.exe", "services.exe", "wininit.exe"}
TEMP = re.compile(r"\\(Temp|AppData)\\|^/tmp/|^/dev/shm/|^/var/tmp/|/\.\w", re.I)


def windows(d: Path) -> None:
    procs = list(csv.DictReader(open(d / "win-ws07-processes.csv")))
    byid = {p["pid"]: p for p in procs}
    counts = Counter(p["name"].lower() for p in procs)
    for p in procs:
        name, path = p["name"].lower(), p["path"]
        parent = byid.get(p["ppid"], {}).get("name")
        if name in ("svchost.exe", "lsass.exe", "services.exe", "csrss.exe") and path and not path.lower().startswith(r"c:\windows\system32"):
            print(f"W1 pid {p['pid']:>5} {p['name']} runs from {path}")
        if name in PARENT and parent not in PARENT[name]:
            print(f"W2 pid {p['pid']:>5} {p['name']} parent is {parent} (expected {', '.join(map(str, PARENT[name]))})")
        if name in SINGLE and counts[name] > 1:
            print(f"W3 pid {p['pid']:>5} {p['name']} is one of {counts[name]} instances")
        if name == "powershell.exe" and re.search(r"-ep bypass|-enc|\\Temp\\", p["cmdline"], re.I):
            print(f"W5 pid {p['pid']:>5} {p['cmdline']}")
        if name in ("cmd.exe", "powershell.exe") and parent == "WmiPrvSE.exe":
            print(f"W6 pid {p['pid']:>5} {p['name']} spawned by WmiPrvSE.exe: {p['cmdline']}")
    for a in csv.DictReader(open(d / "win-ws07-autoruns.csv")):
        if a["signed"] != "yes":
            print(f"W4 {a['location']} {a['name']} -> {a['value']}")


def linux(d: Path) -> None:
    lines = (d / "lnx-web02-ps.txt").read_text().splitlines()[1:]
    ps = {}
    for line in lines:
        pid, ppid, user, comm, exe = line.split(None, 4)
        ps[pid] = (ppid, user, comm, exe)
    for pid, (ppid, user, comm, exe) in ps.items():
        if "(deleted)" in exe or TEMP.search(exe):
            print(f"L1 pid {pid:>5} {comm} exe={exe} user={user}")
        if user == "www-data" and comm in ("sh", "bash", "dash", "python3", "perl"):
            print(f"L2 pid {pid:>5} {comm} under web server user (parent {ps.get(ppid, ('', '', '?'))[2]} {ppid})")
    section = ""
    for line in (d / "lnx-web02-misc.txt").read_text().splitlines():
        if line.startswith("###"):
            section = line
            continue
        if "passwd" in section and line.split(":")[2:3] == ["0"] and not line.startswith("root:"):
            print(f"L3 UID 0 account: {line}")
        if "ss -tlnp" in section:
            port = int(line.split()[3].rsplit(":", 1)[1])
            if port not in (22, 80, 443):
                print(f"L4 listener: {line.strip()}")
        if ("ExecStart=" in line and TEMP.search(line.split("=", 1)[1])) or ("crontab" in section and "| sh" in line):
            print(f"L5 {section[4:]}: {line.strip()}")
        if "-perm -4000" in section and TEMP.search(line):
            print(f"L6 SUID in unusual place: {line}")


def main() -> None:
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    d = Path(sys.argv[1])
    print("== Windows WS07")
    windows(d)
    print("== Linux WEB02")
    linux(d)


if __name__ == "__main__":
    main()
