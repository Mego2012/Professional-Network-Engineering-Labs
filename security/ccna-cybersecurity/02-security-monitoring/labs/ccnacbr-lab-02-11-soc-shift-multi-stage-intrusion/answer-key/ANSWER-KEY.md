# Answer Key — Lab 02-11

## What actually happened

| # | Time (UTC) | Activity | Verdict | Evidence | Topics |
|---|---|---|---|---|---|
| A | 13:05–13:08 | 198.51.100.44 port sweep then SQLi (tautology, UNION SELECT name,card_no, SLEEP) against SHOP-WEB01 | **True positive — attack.** Server answered `200 OK` to every injection; the NGFW logged `allow`; no WAF log exists | SIDs 9011001–9011003, ngfw.csv | 2.1, 2.5, 2.6 |
| B | 13:13–13:40 | AI-polished spear-phish (SPF/DKIM/DMARC pass for a newly registered lookalike domain) → `.docm` → WINWORD → `powershell -nop -w hidden -enc` → TLS beacon every 120 s (cv 0.018) to telemetry-sync.example → DNS TXT tunnel exfiltrating HR data | **True positive — compromise of PC-HR03** | email.log, proxy.log, sysmon.jsonl (parent/child), beacon view, SID 9011004, 9011005 | 2.7, 2.8, 2.9, 2.2, 2.4 |
| C | 13:24:59–13:25:50 | Unmanaged MAC 02:00:00:00:01:99 (no inventory entry) claims the gateway 10.20.10.1 | **True positive — ARP spoofing (MITM)**, not an HA failover (HA uses a virtual MAC that does not change, and the device is not in inventory) | `arp` view | 2.5 |
| D | 13:50 | 600 SYNs/2.4 s from LOADGEN01 to the shop | **Benign true positive** — CHG-4471 load test; the P1 should be cancelled | change-calendar.csv, `context` view | 2.5, 2.4.f |
| E | 13:00 | VSCAN01 sweep of the server VLAN | Benign — CHG-4402 | change-calendar.csv | 2.4 |
| F | 13:55 | 2 GB from BKP01 to backup.vendor.example (192.0.2.60) | Benign — CHG-4480, category business, svc-backup account | proxy.log, ngfw.csv | 2.2.a, 2.2.e |

Decoded PowerShell: `Write-Output 'LAB SIMULATION ONLY'` (UTF-16LE base64).

## Handover errors (planted faults)

| Item | Error | Correct action |
|---|---|---|
| 1 | Approved load test treated as DDoS | Check the change calendar first; cancel the P1, tune 9011006 to exclude LOADGEN01 during CHG windows |
| 2 | Name-based trust ("telemetry") | Regular 120 s beacon from powershell.exe after a macro — escalate as compromise |
| 3 | ARP change assumed HA failover | Unknown MAC, not in inventory; enable DAI/port security, locate the port |
| 4 | "WAF blocks it" — no evidence | 200 responses and NGFW allow; check DB/app logs for data access (card_no) |
| 5 | Suppressions hide the real incident | Remove the /16 suppression for 9011005 and the global 9011004 suppression; suppress only by known-benign source |
| 6 | Large approved backup chased as exfiltration | Scheduled change, service account, business category — the real exfiltration was 6.9 KB of DNS |

## Priority order (success criteria)

1. B — contain PC-HR03 (isolate, preserve memory/disk, block telemetry-sync.example and 203.0.113.177, reset dana's credentials).
2. A — SHOP-WEB01 possible card data exposure: preserve web/DB logs, check for data returned, patch/parameterise queries.
3. C — find the rogue device on the user VLAN (switch MAC table → port), shut the port, enable DAI.
4. D/E/F — close as benign with the change references; fix the suppressions.
