# Lab 05-06 — Incident Investigation: Evidence Verification, UTC Super-Timeline and Attack Attribution

| Item | Value |
|---|---|
| Lab ID | `ccst-lab-05-06-incident-investigation-timeline-and-attribution` |
| Track / Module | Security — CCST Cybersecurity — [05 Incident Handling](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 240 minutes |
| Platforms | Any analyst VM or computer with Python 3 (VirtualBox, VMware Workstation, Hyper-V, physical) |
| Requirements | Python 3.10+; all evidence is synthetic and included in `data/evidence/`; optional ELK/Wazuh indexer |
| Exam mapping | CCST Cybersecurity 100-160 — 5.1, 5.2, 5.4 |
| Validation status | Static review — `build_timeline.py` and `inject-faults.sh` were run here on the included synthetic evidence (outputs below) |

> All IP addresses, accounts and events are synthetic (RFC 1918 / RFC 5737 documentation
> ranges). No real organisation or person is described.

## 1. Objective

- Verify evidence integrity before analysis and react correctly to a hash mismatch (chain of custody).
- Normalise logs with different time formats and zones (UTC, local with offset, local **without** zone or year) into one UTC super-timeline with source references.
- Separate noise (scanner, help-desk typo) from the intrusion, identify patient zero, initial access vector, lateral movement, data accessed, exfiltration, anti-forensics and persistence.
- Map the intrusion to the Cyber Kill Chain and MITRE ATT&CK, describe the TTPs, build a Diamond Model and state what attribution is (and is not) supported by evidence.
- Write an incident report structured by the NIST SP 800-61 phases, including escalation timing.

## 2. Scenario

On 18 December 2026 the SIEM raised "Audit log cleared" on file server FS01. The ticket
([soc-ticket.txt](data/evidence/soc-ticket.txt)) shows escalation and containment, but nobody has
yet explained *how* the attacker got in, *what* they took or *whether they are still there*.
You receive four log extracts from the evidence custodian with a `SHA256SUMS` file. The incident
manager needs a report for management and legal by the end of the day.

## 3. Required Devices

| Device | Role | Suggested image | Qty |
|---|---|---|---|
| ANALYST01 | Analysis workstation | Ubuntu 24.04 Desktop VM or your own computer with Python 3 | 1 |

### Network in the evidence (for context — not built)

| Zone | Subnet | Hosts in the logs |
|---|---|---|
| DMZ | 10.0.120.0/24 | WEB01 10.0.120.30 (nginx, PHP upload app) |
| Internal servers | 10.0.121.0/24 | APP01 10.0.121.40 (Linux, clock UTC+01:00), FS01 10.0.121.21 (Windows file server) |
| Users | 10.0.140.0/24 | Help desk PC 10.0.140.25 |
| Internet (documentation ranges) | 192.0.2.0/24, 198.51.100.0/24, 203.0.113.0/24 | Scanner 192.0.2.10, actor 203.0.113.45, drop server 198.51.100.77 |

## 4. Topology

```mermaid
flowchart LR
    INET(("Internet<br/>203.0.113.45 actor<br/>198.51.100.77 drop<br/>192.0.2.10 scanner")) --- FW01["FW01<br/>fw01.log (UTC)"]
    FW01 --- DMZ(("DMZ 10.0.120.0/24"))
    DMZ --- WEB01["WEB01 10.0.120.30<br/>web01-access.log (-05:00)"]
    FW01 --- INT(("Servers 10.0.121.0/24"))
    INT --- APP01["APP01 10.0.121.40<br/>app01-auth.log (local, no zone)"]
    INT --- FS01["FS01 10.0.121.21<br/>fs01-security.csv (UTC)"]
    FW01 --- USR(("Users 10.0.140.0/24"))
```

## 5. IP Addressing Table

| Host | IPv4 | Time format in its log |
|---|---|---|
| FW01 | (inter-zone firewall) | ISO 8601 UTC `Z` |
| WEB01 | 10.0.120.30 | nginx `18/Dec/2026:08:58:03 -0500` |
| APP01 | 10.0.121.40 | syslog `Dec 18 15:20:11` — Europe/Berlin (UTC+01:00) per ticket |
| FS01 | 10.0.121.21 | `TimeCreatedUtc` ISO UTC |
| Help desk PC | 10.0.140.25 | — |

## 6. VLAN Table

Not applicable — no network is built; zones in the evidence are described in section 3.

## 7. Configuration Files

| File | Purpose |
|---|---|
| [data/evidence/](data/evidence/) | `fw01.log`, `web01-access.log`, `app01-auth.log`, `fs01-security.csv`, `soc-ticket.txt`, `SHA256SUMS` |
| [scripts/build_timeline.py](scripts/build_timeline.py) | Hash verification + UTC super-timeline + ATT&CK hints |
| [scripts/inject-faults.sh](scripts/inject-faults.sh) | Instructor: creates a tampered working copy |
| [data/incident-report-template.md](data/incident-report-template.md) | Report outline by NIST phase |

## 8. Implementation Steps

**Task 1 — Receive and verify the evidence (5.2)**

1. Instructor (or you, to practise): `bash scripts/inject-faults.sh data/evidence /cases/2026-003/received`.
2. `python3 scripts/build_timeline.py --evidence /cases/2026-003/received --year 2026 --verify SHA256SUMS` → `app01-auth.log: MISMATCH`, exit 2.
3. Do **not** analyse the mismatching copy. Record the event in the chain-of-custody log (who delivered it, when, observed hash), request a verified copy, and find out what changed: `diff data/evidence/app01-auth.log /cases/2026-003/received/app01-auth.log` (the `useradd` line — the persistence evidence — is missing).
4. Continue with the verified originals: `--evidence data/evidence --verify SHA256SUMS` → all OK.

**Task 2 — The time-zone trap (5.1, 5.2)**

1. Build the timeline **without** reading the ticket note: `python3 scripts/build_timeline.py --evidence data/evidence --year 2026 --out naive.csv`.
2. Find the contradiction: FS01 records an SMB logon *from APP01* at 14:31:22Z, but APP01's SSH log-in appears at 15:20:11Z — the attacker used APP01 before reaching it?
3. Read `soc-ticket.txt`: APP01's clock is UTC+01:00. Rebuild: `--auth-tz +01:00 --out timeline.csv`. The sequence is now causal. Write one paragraph on why every timeline must record the source time zone and why NTP + UTC logging belongs in *Preparation*.

**Task 3 — Separate signal from noise (5.1)**

In `timeline.csv` classify every row as *attack*, *noise* or *benign*:
- 192.0.2.10 at 13:40 — scanner, denied or 404 — noise (still a precursor).
- 10.0.140.25 web request and the 4625 at 15:20 — benign (help-desk typo).
- Everything linked to 203.0.113.45, WEB01 → APP01 → FS01, and 198.51.100.77 — attack.
Decide when a Tier 1 analyst *could* have escalated earlier (e.g. `POST /upload.php` followed by `GET /uploads/cmd.php?c=id`) and which detection rule would have caught it.

**Task 4 — Scope and patient zero (5.1, 5.2)**

Answer with row references:
1. Patient zero and initial access vector (WEB01, upload of a web shell via `upload.php`).
2. How credentials were obtained (`.env` file read through the web shell → `svc_backup`).
3. Lateral movement path and protocol (WEB01 → APP01 SSH; APP01 → FS01 SMB).
4. Data accessed (`payroll-2026.xlsx`, `cardholder-refunds.csv`) and its classification.
5. Exfiltration: destination, size, time (≈ 700 MB to 198.51.100.77:443 at 14:45Z).
6. Anti-forensics and persistence (1102 log clear at 15:05Z; local account `sysupdate` added to `sudo` at 15:06Z; beacon-like 2 KB connection at 15:30Z).
7. Dwell time: first malicious event to detection (ticket 15:12Z) and to containment (16:20Z).
Use `--ip 10.0.121.40` or `--ip app01` to pivot per host.

**Task 5 — Map, model and attribute (5.2)**

1. Kill Chain table: Recon (scan? — note it was a *different* source), Delivery/Exploitation (upload), Installation (web shell, later `sysupdate`), C2 (web shell over HTTPS, 15:30 connection), Actions on Objectives (collection and exfiltration).
2. ATT&CK: confirm or correct each `attack_hint` (they are keyword hints — e.g. the 4625 help-desk row is falsely tagged). Final list should include T1190, T1505.003, T1552.001, T1078, T1021.004, T1021.002, T1039, T1048, T1070.001, T1136.001, T1098.
3. TTP summary in three sentences.
4. Diamond Model: adversary (unknown), capability (PHP web shell, curl, smbclient, valid credentials), infrastructure (203.0.113.45, 198.51.100.77), victim (WEB01, APP01, FS01, `svc_backup`, finance data). Pivot: list everything else that talked to 198.51.100.77.
5. Attribution statement: what the evidence supports (one operator using one source IP, hands-on-keyboard, ~70 minutes) and what it does not (identity, nation or group — IPs and tools are easy to borrow). Explain why defenders rarely need named attribution to respond.

**Task 6 — Report (5.4)**

Complete [incident-report-template.md](data/incident-report-template.md) (≤ 4 pages). Include the
evidence-integrity incident from task 1, containment gaps (e.g. the web shell and `sysupdate`
account must be removed; `.env` secrets rotated; WEB01 was isolated after APP01), regulatory
questions (cardholder data → PCI DSS; payroll → state law) and 5 lessons-learned items.

## 9. Verification

| Check | Evidence | Proves |
|---|---|---|
| Integrity | MISMATCH detected, custody note, verified originals used | Evidence handling (5.2) |
| Time normalisation | Naive vs corrected timeline and explanation | Log analysis, preparation (5.1, 5.4) |
| Triage | Attack/noise/benign classification, earliest escalation point | Identifying suspicious events, escalation (5.1) |
| Scope | Seven answers with row references | Artefacts and investigation (5.2) |
| Models | Kill Chain, corrected ATT&CK list, TTPs, Diamond, attribution statement | Attack attribution (5.2) |
| Report | NIST-structured report | IR elements (5.4) |

## 10. Expected Output

Produced by running the scripts here on the included evidence:

```text
$ bash scripts/inject-faults.sh data/evidence /cases/2026-003/received
Working copy with one tampered file created in /cases/2026-003/received (SHA256SUMS left unchanged).
$ python3 scripts/build_timeline.py --evidence /cases/2026-003/received --year 2026 --auth-tz +01:00 --verify SHA256SUMS
[hash] fw01.log: OK
[hash] web01-access.log: OK
[hash] app01-auth.log: MISMATCH
[hash] fs01-security.csv: OK
[hash] soc-ticket.txt: OK
STOP: evidence integrity check failed - record it in the custody log and get a verified copy

$ python3 scripts/build_timeline.py --evidence data/evidence --year 2026 --auth-tz +01:00 --verify SHA256SUMS   (excerpt)
2026-12-18T13:58:10Z,web01-access.log:4,web01,"src=203.0.113.45 ""POST /upload.php HTTP/1.1"" 200 ...",T1190 Exploit Public-Facing Application / T1505.003 Web Shell
2026-12-18T13:59:05Z,web01-access.log:6,web01,"src=203.0.113.45 ""GET /uploads/cmd.php?c=cat%20/opt/app/.env ...",T1552.001 Unsecured Credentials: Credentials In Files
2026-12-18T14:20:11Z,app01-auth.log:3,app01,sshd[2211]: Accepted password for svc_backup from 10.0.120.30 port 40122 ssh2,T1078 Valid Accounts; T1021.004 Remote Services: SSH
2026-12-18T14:31:22Z,fs01-security.csv:2,fs01,EventID=4624 LAB\svc_backup Logon type 3 from 10.0.121.40: ...,T1021.002 Remote Services: SMB/Windows Admin Shares
2026-12-18T14:33:51Z,fs01-security.csv:5,fs01,EventID=4663 LAB\svc_backup: Object access ReadData: D:\Shares\Finance\cardholder-refunds.csv,T1039 Data from Network Shared Drive
2026-12-18T14:45:10Z,fw01.log:7,fw01,action=allow src=10.0.121.40 ... dst=198.51.100.77 dport=443 proto=tcp bytes=734003200,T1048 ...
2026-12-18T15:05:33Z,fs01-security.csv:6,fs01,EventID=1102 LAB\svc_backup: The audit log was cleared,T1070.001 Indicator Removal: Clear Windows Event Logs
2026-12-18T15:06:00Z,app01-auth.log:6,app01,"useradd[3001]: new user: name=sysupdate, ...",T1136.001 Create Account: Local Account

Naive run (no --auth-tz): the APP01 "Accepted password" row appears at 2026-12-18T15:20:11Z,
49 minutes AFTER FS01's logon from APP01 at 14:31:22Z - the contradiction of task 2.
```

Dwell time: initial access 13:58Z → detection 15:12Z ≈ 1 h 14 min; → containment of APP01 16:20Z ≈ 2 h 22 min.

## 11. Troubleshooting Scenarios

**Fault A — hash MISMATCH (task 1)** — do not "fix" the SUMS file. Stop, document, obtain a verified copy; find out who handled the file. A missing line is exactly what an attacker or careless admin would remove.

**Fault B — impossible order of events** — check every source's time zone and clock offset (ticket note, `00-time` collection from lab 05-03). Syslog without year/zone is common; record your assumption in the report.

**Fault C — `ValueError` parsing the auth log** — a line with a different format (e.g. RFC 5424 timestamps). The script expects classic `Mon DD HH:MM:SS`; adjust the parser or pre-convert, and document the change (tool validation).

**Fault D — everything is tagged with a technique** — keyword hints are deliberately naive (the help-desk 4625 is tagged SMB). Analysts confirm each mapping from context.

## 12. Final Solution

Verified evidence with a documented integrity incident, a corrected UTC super-timeline
(`timeline.csv`) with attack/noise/benign labels, scope answers with references, Kill Chain and
corrected ATT&CK mapping, Diamond Model with pivot, a careful attribution statement and a
NIST-structured incident report with dwell-time metrics and lessons learned.

## 13. Lessons Learned

- Verify before you analyse; integrity problems are findings, not obstacles.
- Time is the backbone of an investigation — normalise to UTC and record every assumption.
- Correlating four sources reveals what none shows alone (web shell → credentials → lateral movement → exfiltration).
- Tools suggest; analysts decide (false technique tags, red-herring scanner).
- Attribution to behaviour and infrastructure is useful; naming an actor needs far more evidence and is seldom required to respond.

## 14. Cleanup and Reset

`rm -rf /cases/2026-003 naive.csv timeline.csv` (synthetic data only). The original `data/evidence/` files must stay unchanged — `sha256sum -c SHA256SUMS` inside it should report all OK.
