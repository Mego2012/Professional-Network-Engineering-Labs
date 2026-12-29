# Answer Key — Lab 02-08 Case CORP-2026-1214

## Attack chain (UTC, 14 Dec 2026)

| Time | Evidence | Stage | Exam topic |
|---|---|---|---|
| 08:40 | helpdesk-ticket.txt | Vishing with a cloned manager's voice → MFA push approved and one code read out | 2.7 (generative-AI social engineering) |
| 09:00 | email-gateway.log mid 7781 | Macro-enabled `.docm` delivered: sender matched allow-list `*.example`, sandbox skipped | 2.2.g, 2.7 |
| 09:05:00 | sysmon EID 1 | OUTLOOK → WINWORD opens `Remittance_1214.docm` | 2.8 malware delivery |
| 09:05:18 | sysmon EID 1 (decoded) | WINWORD → hidden PowerShell with `-EncodedCommand` | 2.8 |
| 09:05:19 | sysmon EID 3 + web-filter.log | Download/registration to `updates-cdn.example` (203.0.113.120), category *uncategorized*, allowed | 2.2.f, 2.8 C2 |
| 09:05:21–31 | sysmon EID 11/1, av.log | `svc_update.exe` written to an AV-excluded path, started, scheduled task "OneDrive Sync Helper" every 5 min | 2.8 malware/persistence |
| 09:05:40 → 10:00 | sysmon EID 3 (12×), web-filter.log | Beacon to `updates-cdn.example:443` every ~300 s (cv ≈ 0.02) | 2.8 C2 |
| 10:05:00 | sysmon EID 1, av.log | `vssadmin delete shadows /all /quiet` — behaviour rule in **audit** mode, no block | 2.8 ransomware |
| 10:05:10–30 | sysmon EID 11/23 | 40 files on `\\FS01\finance` rewritten as `.locked`, originals deleted, `HOW_TO_RECOVER.txt` | 2.8 ransomware |
| 11:00–11:05 | app-events.jsonl | Separate finding: `labinventory.exe` on SRV-APP02 crashes 5× with 0xc0000409 (stack buffer overrun) — possible exploitation attempt, needs its own investigation | 2.8 buffer overflow |

## Control gaps (the planted faults)

| # | Gap | Fix |
|---|---|---|
| F1 | Email allow-list `*.example` and "skip sandbox for allow-listed senders" | Allow-list exact domains only; never skip attachment sandboxing; block macro-enabled Office files from the Internet |
| F2 | Web filter allows *uncategorized* / newly-seen domains | Block or isolate uncategorized; alert on first-seen domains |
| F3 | Sysmon excludes all PowerShell network connections (`configs/sysmon-lab.xml`) | Remove the `Image ... powershell.exe` exclusion (keep DNS/53 exclusion if needed) |
| F4 | AV path exclusion under user-writable `%TEMP%` | Remove; exclusions only for specific, non-user-writable paths, reviewed regularly |
| F5 | Behaviour rule for shadow-copy deletion in audit mode | Switch to block; alert SOC on `vssadmin delete shadows`, `wmic shadowcopy delete`, `wbadmin delete catalog` |
| F6 | MFA push approved under social pressure | Number matching / phishing-resistant MFA (FIDO2), call-back procedure, report-the-call campaign |

## Success criteria

Decoded payload quoted; beacon interval 300 s ± 2 % identified; 40 affected files counted on FS01; process tree
OUTLOOK→WINWORD→POWERSHELL→svc_update→(schtasks, vssadmin) drawn; crash code 0xc0000409 explained; all six gaps listed with fixes.
