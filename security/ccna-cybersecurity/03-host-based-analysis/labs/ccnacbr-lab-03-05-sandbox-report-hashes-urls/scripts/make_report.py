#!/usr/bin/env python3
"""Write the synthetic sandbox report for lab 03-05 (format invented for the lab, modelled on common sandbox sections).

The hashes are computed from data/sample-invoice_7731.js.txt so the learner can verify them; every behaviour in
the report is synthetic. Usage: python3 make_report.py SAMPLE OUT.json
"""
from __future__ import annotations

import hashlib
import json
import sys
from pathlib import Path


def main() -> None:
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    data = Path(sys.argv[1]).read_bytes()
    rep = {
        "report_format": "lab-sandbox/1",
        "analysis": {"id": "LSB-2026-1207-0193", "started": "2026-12-07T10:02:11Z", "duration_s": 300,
                     "environment": {"os": "Windows 10 22H2 x64", "office": "Microsoft 365 Apps", "network": "simulated Internet + DNS sinkhole",
                                     "user": "lab-user", "hostname": "SBX-W10-03"}},
        "target": {"filename": "invoice_7731.js", "size": len(data), "type": "JScript (Windows Script Host)",
                   "md5": hashlib.md5(data).hexdigest(), "sha1": hashlib.sha1(data).hexdigest(),  # noqa: S324
                   "sha256": hashlib.sha256(data).hexdigest()},
        "verdict": {"score": 8.4, "max": 10, "classification": "malicious", "family_guess": "generic JS downloader"},
        "signatures": [
            {"name": "script_spawns_powershell", "severity": 3, "description": "wscript.exe started powershell.exe with an encoded command"},
            {"name": "downloads_executable", "severity": 3, "description": "HTTP GET returned a PE file (MZ header)"},
            {"name": "persistence_runkey", "severity": 3, "description": "Run key value created pointing to a file in %APPDATA%"},
            {"name": "long_sleep", "severity": 2, "description": "Sample slept 120 s before network activity (sandbox evasion)"},
            {"name": "contacts_newly_registered_domain", "severity": 2, "description": "Domain registered < 30 days before analysis"},
            {"name": "queries_public_ip", "severity": 1, "description": "Requested the host's public IP from an IP-echo service"}],
        "processes": [
            {"pid": 2112, "ppid": 1980, "image": "C:\\Windows\\System32\\wscript.exe", "cmdline": "wscript.exe C:\\Users\\lab-user\\Downloads\\invoice_7731.js"},
            {"pid": 3348, "ppid": 2112, "image": "C:\\Windows\\System32\\WindowsPowerShell\\v1.0\\powershell.exe",
             "cmdline": "powershell -nop -w hidden -enc SQBFAFgAIAAoACcATABBAEIAJwApAA=="},
            {"pid": 4016, "ppid": 3348, "image": "C:\\Users\\lab-user\\AppData\\Roaming\\Fwupd\\fwupd.exe", "cmdline": "fwupd.exe /silent"}],
        "files": [
            {"op": "write", "path": "C:\\Users\\lab-user\\AppData\\Roaming\\Fwupd\\fwupd.exe", "size": 241664,
             "sha256": "5f0c1a7e8d2b4c6a9e1f3b5d7c9a0e2f4b6d8a1c3e5f7a9b0c2d4e6f8a1b3c5d", "note": "synthetic hash"},
            {"op": "write", "path": "C:\\Users\\lab-user\\AppData\\Local\\Temp\\~tmp81.dat", "size": 1024}],
        "registry": [{"op": "set", "key": "HKCU\\Software\\Microsoft\\Windows\\CurrentVersion\\Run", "value": "FwUpdate",
                      "data": "C:\\Users\\lab-user\\AppData\\Roaming\\Fwupd\\fwupd.exe /silent"}],
        "mutexes": ["Global\\fw-7731-lab"],
        "network": {
            "dns": [{"query": "cdn-invoices.example", "type": "A", "answer": "203.0.113.88"},
                    {"query": "ip-echo.example.net", "type": "A", "answer": "198.51.100.9"},
                    {"query": "telemetry.microsoft-update.example", "type": "A", "answer": "NXDOMAIN"}],
            "http": [{"time_offset_s": 121.4, "method": "GET", "url": "http://cdn-invoices.example/dl/fw.bin", "status": 200,
                      "content_type": "application/octet-stream", "user_agent": "Mozilla/5.0 (Windows NT; LabSbx)"},
                     {"time_offset_s": 122.0, "method": "GET", "url": "http://ip-echo.example.net/", "status": 200},
                     {"time_offset_s": 180.6, "method": "POST", "url": "https://203.0.113.88:8443/gate.php", "status": 200,
                      "bytes_out": 412, "note": "repeats every 60 s"}],
            "tcp": [{"dst": "203.0.113.88", "port": 80}, {"dst": "198.51.100.9", "port": 80}, {"dst": "203.0.113.88", "port": 8443}]},
        "mitre_attack": ["T1059.007", "T1059.001", "T1105", "T1547.001", "T1497.003", "T1071.001", "T1016"],
        "screenshots": 3,
        "dropped_files_retained": False,
    }
    Path(sys.argv[2]).write_text(json.dumps(rep, indent=2) + "\n")
    print(f"report for sha256 {rep['target']['sha256']} written to {sys.argv[2]}")


if __name__ == "__main__":
    main()
