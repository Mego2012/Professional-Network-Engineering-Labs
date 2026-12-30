#!/usr/bin/env python3
"""Static hardening audit of a Cisco IOS XE configuration, organised like CIS benchmark sections
(management plane, control plane, data plane). The check list is this lab's own wording - it is NOT the CIS
benchmark text; use the licensed CIS Cisco IOS XE benchmark (and CIS-CAT) for a formal assessment.

Usage: python3 hardening_audit.py R1.cfg [--json]
Exit code: number of failed Level-1 checks.
"""
from __future__ import annotations

import argparse
import json
import re
import sys

# id, level, plane, title, kind ('present' = pattern must exist, 'absent' = must not exist), regex
CHECKS = [
    ("MP-1", 1, "management", "AAA new-model enabled", "present", r"^aaa new-model"),
    ("MP-2", 1, "management", "Login authentication uses a server group with local fallback",
     "present", r"^aaa authentication login \S+ group \S+ local"),
    ("MP-3", 1, "management", "Command accounting to a TACACS+ group", "present", r"^aaa accounting commands 15 \S+ start-stop group"),
    ("MP-4", 1, "management", "Enable secret uses a strong hash (scrypt/sha256)", "present", r"^enable (algorithm-type (scrypt|sha256) )?secret"),
    ("MP-5", 1, "management", "No 'enable password' (reversible)", "absent", r"^enable password"),
    ("MP-6", 1, "management", "No local user with reversible 'password'", "absent", r"^username \S+ .*\bpassword\b"),
    ("MP-7", 1, "management", "VTY allows SSH only", "absent", r"transport input .*telnet|transport input all"),
    ("MP-8", 1, "management", "VTY access-class restricts sources", "present", r"^line vty[\s\S]*?^ access-class \S+ in"),
    ("MP-9", 1, "management", "SSH version 2", "present", r"^ip ssh version 2"),
    ("MP-10", 1, "management", "Plain HTTP server disabled", "present", r"^no ip http server"),
    ("MP-11", 1, "management", "No SNMP community strings (v1/v2c)", "absent", r"^snmp-server community"),
    ("MP-12", 1, "management", "SNMPv3 with authPriv", "present", r"^snmp-server group \S+ v3 priv"),
    ("MP-13", 1, "management", "NTP authentication enabled", "present", r"^ntp authenticate"),
    ("MP-14", 1, "management", "NTP server bound to a trusted key", "present", r"^ntp server \S+ key \d+"),
    ("MP-15", 1, "management", "Remote syslog configured", "present", r"^logging host "),
    ("MP-16", 2, "management", "Syslog transported with TLS", "present", r"^logging host \S+ transport tls"),
    ("MP-17", 1, "management", "Timestamps on log messages", "present", r"^service timestamps log datetime"),
    ("MP-18", 1, "management", "Login brute-force protection", "present", r"^login block-for"),
    ("MP-19", 2, "management", "Configuration change logging (archive log config)", "present", r"^ log config"),
    ("MP-20", 1, "management", "Exec timeout on VTY", "present", r"^line vty[\s\S]*?^ exec-timeout ([1-9]|10) "),
    ("MP-21", 1, "management", "Login banner", "present", r"^banner (login|motd)"),
    ("CP-1", 2, "control", "Control-plane policing applied", "present", r"^control-plane\n service-policy input"),
    ("CP-2", 1, "control", "No IP source routing", "present", r"^no ip source-route"),
    ("DP-1", 1, "data", "uRPF on the Internet interface", "present", r"ip verify unicast source reachable-via rx"),
    ("DP-2", 1, "data", "No proxy ARP on interfaces (outside)", "present", r"no ip proxy-arp"),
    ("DP-3", 2, "data", "No CDP on the untrusted interface", "present", r"no cdp enable"),
    ("DP-4", 2, "data", "No ICMP redirects on interfaces", "present", r"no ip redirects"),
]


def audit(text: str) -> list[dict]:
    out = []
    for cid, level, plane, title, kind, rx in CHECKS:
        found = re.search(rx, text, re.M) is not None
        ok = found if kind == "present" else not found
        out.append({"id": cid, "level": level, "plane": plane, "title": title, "result": "PASS" if ok else "FAIL"})
    return out


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("config")
    ap.add_argument("--json", action="store_true")
    a = ap.parse_args()
    with open(a.config, encoding="utf-8") as fh:
        res = audit(fh.read())
    if a.json:
        print(json.dumps(res, indent=1))
    else:
        for r in res:
            print(f"{r['result']}  L{r['level']} {r['id']:5} {r['plane']:10} {r['title']}")
    l1_fail = sum(r["result"] == "FAIL" and r["level"] == 1 for r in res)
    passed = sum(r["result"] == "PASS" for r in res)
    print(f"score {passed}/{len(res)} - level-1 failures: {l1_fail}")
    return l1_fail


if __name__ == "__main__":
    sys.exit(main())
