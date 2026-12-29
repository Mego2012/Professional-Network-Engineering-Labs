#!/usr/bin/env python3
"""Label raw log lines with the technology that produced them, using regular expressions (4.1 + 4.10).

Usage:
    python3 identify_source.py ../samples/mixed-events.log
    python3 identify_source.py --explain ../samples/mixed-events.log     # show which pattern matched
    python3 identify_source.py --artefacts ../samples/mixed-events.log   # also pull IPs, ports, hashes, URLs

The patterns are deliberately readable. Troubleshooting scenario 2 asks you to repair a broken one.
"""
from __future__ import annotations

import argparse
import re

# Order matters: the first matching pattern wins.
PATTERNS = [
    ("Network application control (protocol identified on a port it does not own)",
     r'"app_proto"\s*:\s*"(ssh|bittorrent|tor)"'),
    ("IDS/IPS (Suricata eve.json alert)", r'"event_type"\s*:\s*"alert"'),
    ("Firewall (Cisco ASA syslog)", r"%ASA-[0-7]-[0-9]{6}:"),
    ("Proxy (Squid access.log)", r"^[0-9]{10}\.[0-9]{3}\s+[0-9]+\s+\S+\s+(TCP|UDP|NONE)_[A-Z_]+/[0-9]{3}\s"),
    ("Antivirus (ClamAV)", r":\s\S+\sFOUND$"),
    ("Antivirus (endpoint AV)", r"\sAV:\s.*\bthreat="),
    ("Transaction data (NetFlow via nfdump)", r"^[0-9]{4}-[0-9]{2}-[0-9]{2} [0-9:.]+\s+[0-9:.]+\s+(TCP|UDP|ICMP)\s"),
    ("Endpoint telemetry (Sysmon)", r'"EventID"\s*:\s*[0-9]+'),
]
COMPILED = [(name, re.compile(rx)) for name, rx in PATTERNS]

ARTEFACTS = {
    "ipv4": re.compile(r"\b(?:[0-9]{1,3}\.){3}[0-9]{1,3}\b"),
    # a port is only taken when it follows an IPv4 address (a.b.c.d:port or a.b.c.d/port) or a JSON *_port key
    "port": re.compile(r'(?:\b(?:[0-9]{1,3}\.){3}[0-9]{1,3}[:/]|"(?:src|dest)_port":\s*|Port":\s*)([0-9]{1,5})\b'),
    "sha256": re.compile(r"\b[0-9a-fA-F]{64}\b"),
    "url": re.compile(r"\bhttps?://[^\s\"']+"),
    "windows_path": re.compile(r"[A-Za-z]:\\\\?[^\"\s]+"),
    "api_call": re.compile(r'"StartFunction"\s*:\s*"([A-Za-z]+)"'),
}


def classify(line: str):
    for name, rx in COMPILED:
        m = rx.search(line)
        if m:
            return name, rx.pattern, m.group(0)
    return "UNKNOWN", None, None


def main() -> None:
    ap = argparse.ArgumentParser(description="Map raw events to source technologies with regex")
    ap.add_argument("logfile")
    ap.add_argument("--explain", action="store_true")
    ap.add_argument("--artefacts", action="store_true")
    args = ap.parse_args()
    with open(args.logfile, encoding="utf-8") as fh:
        for n, line in enumerate(fh, 1):
            line = line.rstrip("\n")
            if not line.strip():
                continue
            name, pattern, hit = classify(line)
            print(f"L{n:02d}  {name}")
            if args.explain and pattern:
                print(f"      pattern {pattern!r} matched {hit!r}")
            if args.artefacts:
                for kind, rx in ARTEFACTS.items():
                    found = sorted({m.group(1) if rx.groups else m.group(0) for m in rx.finditer(line)})
                    if found:
                        print(f"      {kind:12} {', '.join(found)}")


if __name__ == "__main__":
    main()
