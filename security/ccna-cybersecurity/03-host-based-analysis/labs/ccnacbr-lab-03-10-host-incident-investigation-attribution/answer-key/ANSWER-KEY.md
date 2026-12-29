# Answer Key — Lab 03-10 (case IR-2026-131)

## Planted faults

| # | Fault | How it shows | Correct conclusion |
|---|---|---|---|
| F1 | nginx log read as UTC (it is local time, `+0400`) | Naive timeline puts the web shell at 11:02, after the miner (07:10) | Shell 07:02:19 UTC → `id` 07:02:25 → download 07:03:01 → cron 07:03:20 → miner 07:10:05. Entry = web upload |
| F2 | Handover blames `deploy` | deploy logged in 06:40 from the admin VM 10.20.99.15 with its key and ran a normal reload | Temporal proximity is **indirect** evidence only; every malicious exec is uid 33 (www-data), auid unset (no login session) |
| F3 | Sandbox report is for a different sample | SHA-256 of the report target ≠ E04 (2.3 vs 2.4) | Use it only as related intelligence; submit E04 itself |
| F4 | Custody register hash wrong for E03 | `custody` view: MISMATCH | Re-verify against the original copy, document the discrepancy; until resolved E03 is weakened |
| F5 | E04 has no transfer record | `custody` view gap | Custody break; record holder history and explain |
| F6 | Attribution "LAB-CRANE, high confidence" from a tool name | Commodity miner names are shared/sold | Assets and threat attributable (SHOP02, www-data, 198.51.100.77); actor **not** attributable — low confidence at best |

## Expected write-up

- **Assets:** SHOP02 (web server). **Account:** www-data (service). **Threat:** opportunistic web-shell → cryptominer (T1505.003, T1105,
  T1053.003, T1036.004, T1496). **Actor:** unknown; source 198.51.100.77 (possibly a proxy).
- **IOCs:** 198.51.100.77, 203.0.113.140 (download), 203.0.113.141:3333 (pool), `/tmp/.ICE-unix/.x/kthreadd2`, E04 SHA-256, `thumb_1734.php`,
  cron line. **IOAs:** web server process spawning `sh`/`curl`; a process named like a kernel thread with an executable in /tmp; uid 33
  trying `sudo bash` (privilege-escalation attempt failed 07:20).
- **Evidence types:** best — E04 binary and E05 crontab collected from the host (hashes match); corroborative — nginx log and auditd
  agree on the same commands to the second; indirect — deploy's 06:40 login (time only). The audit SOCKADDR decodes to 203.0.113.141:3333.
- **Custody:** document F4/F5; never analyse originals; working copies verified by hash.
- **Actions:** remove upload endpoint/web shell, kill pid 4502, remove cron, block IOCs, patch `/admin/upload.php` auth, rebuild from a
  known-good image, hunt for the IOAs on other web servers. Do **not** disable deploy without other evidence.
