# Attack mapping worksheet (lab 05-04)

| # | Time (UTC) | Observable (pcap filter / log line) | Source | Kill Chain phase | ATT&CK tactic | Technique ID | Evidence item |
|---|---|---|---|---|---|---|---|
| 1 | | SYNs to many ports from 10.0.110.66 | pcap | Reconnaissance | Reconnaissance | T1595 | |
| 2 | | 404s for /admin, /.git/HEAD ... | nginx access.log | Reconnaissance | Reconnaissance | T1595.003 | |
| 3 | | many "Failed password for webadmin" | auth.log, SIEM | Delivery/Exploitation | Credential Access | T1110.001 | |
| 4 | | "Accepted password for webadmin" | auth.log | Exploitation | Initial Access | T1078 | |
| 5 | | HTTP GET /sysinfo.sh from WEB01 to :8000 | pcap | Installation | Command and Control | T1105 | |
| 6 | | HTTP POST to :8443 with CSV body | pcap | Actions on Objectives | Exfiltration | T1048 / T1041 | |

## Diamond Model
| Feature | Value |
|---|---|
| Adversary | |
| Capability | |
| Infrastructure | |
| Victim | |
| Meta: timestamps, phase, result, direction, methodology | |
