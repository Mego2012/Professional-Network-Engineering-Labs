#!/usr/bin/env python3
"""Persistence hunt over a Linux file tree and a Windows event export, driven by a hunt configuration (lab 03-07).

The configuration lists which Linux locations are inspected and which Windows event IDs are read; a narrow
configuration is a blind spot. Each finding is labelled with the OS component and an ATT&CK technique id.
Usage: python3 persist_hunt.py CONFIG.json LINUX_ROOT WINDOWS_EVENTS.jsonl
"""
from __future__ import annotations

import json
import re
import stat
import sys
from datetime import datetime, timezone
from pathlib import Path

SUSPECT = re.compile(r"/tmp/|/var/tmp/|/dev/shm/|/\.[\w-]+|curl |wget |\| *sh|nohup|\.well-known", re.I)  # noqa: S108 - patterns, not file use
LINUX = {
    "systemd_system": ("etc/systemd/system", "*.service", "T1543.002 systemd service"),
    "systemd_user": ("home", "*/.config/systemd/user/*.service", "T1543.002 systemd user service"),
    "cron_d": ("etc/cron.d", "*", "T1053.003 cron"),
    "crontab": ("etc", "crontab", "T1053.003 cron"),
    "user_crontabs": ("var/spool/cron/crontabs", "*", "T1053.003 cron (user)"),
    "shell_profiles": ("home", "*/.bashrc", "T1546.004 shell configuration"),
    "authorized_keys": ("home", "*/.ssh/authorized_keys", "T1098.004 SSH authorized keys"),
    "ld_preload": ("etc", "ld.so.preload", "T1574.006 dynamic linker hijacking"),
    "rc_local": ("etc", "rc.local", "T1037.004 RC scripts"),
    "passwd_uid0": ("etc", "passwd", "T1136.001 local account (UID 0)"),
    "suid": (".", "**/*", "T1548.001 setuid"),
}
WIN = {1: "process created", 11: "file created", 13: "registry value set", 19: "WMI filter", 20: "WMI consumer",
       21: "WMI binding", 4698: "scheduled task created", 7045: "service installed"}
KNOWN_KEYS = {"ops@admin-ws"}


def mtime(p: Path) -> str:
    return datetime.fromtimestamp(p.stat().st_mtime, timezone.utc).strftime("%Y-%m-%d %H:%M")


def linux(cfg: dict, root: Path) -> None:
    for check in cfg["linux_checks"]:
        base, pattern, tech = LINUX[check]
        for p in sorted((root / base).glob(pattern)):
            if not p.is_file():
                continue
            rel = p.relative_to(root)
            if check == "suid":
                if p.stat().st_mode & stat.S_ISUID and not str(rel).startswith(("usr/bin/", "bin/")):
                    print(f"L {tech:38} {rel}  mode={oct(p.stat().st_mode & 0o7777)}  mtime={mtime(p)}")
                continue
            for line in p.read_text().splitlines():
                hit = False
                if line.lstrip().startswith("#"):
                    continue
                if check == "authorized_keys":
                    hit = line.strip() and line.split()[-1] not in KNOWN_KEYS
                elif check == "passwd_uid0":
                    hit = line.split(":")[2:3] == ["0"] and not line.startswith("root:")
                elif check == "ld_preload":
                    hit = bool(line.strip())
                else:
                    hit = bool(SUSPECT.search(line))
                if hit:
                    print(f"L {tech:38} {rel}: {line.strip()[:90]}  mtime={mtime(p)}")


def windows(cfg: dict, events: Path) -> None:
    for line in events.read_text().splitlines():
        e = json.loads(line)
        if e["EventID"] not in cfg["windows_event_ids"]:
            continue
        detail = (e.get("CommandLine") or e.get("TargetObject", "") + " = " + e.get("Details", "") if e["EventID"] in (1, 13)
                  else e.get("TargetFilename") or e.get("TaskName") or e.get("ImagePath") or e.get("Destination")
                  or e.get("Query") or e.get("Consumer"))
        if e["EventID"] == 13 and "SecurityHealth" in detail:
            continue  # known-good Run value
        print(f"W {e['UtcTime']} {e['Channel']}/{e['EventID']:<5} {WIN.get(e['EventID'], '?'):24} {str(detail)[:110]}")


def main() -> None:
    if len(sys.argv) != 4:
        sys.exit(__doc__)
    cfg = json.loads(Path(sys.argv[1]).read_text())
    print(f"== Linux APP03 ({len(cfg['linux_checks'])} of {len(LINUX)} checks enabled)")
    linux(cfg, Path(sys.argv[2]))
    print(f"== Windows WS12 (event ids {cfg['windows_event_ids']})")
    windows(cfg, Path(sys.argv[3]))


if __name__ == "__main__":
    main()
