# Lab 04-12 — Ransomware Incident Response and Forensic Evidence Handling

| Item | Value |
|---|---|
| Lab ID | `secplus-lab-04-12-ransomware-response-forensics` |
| Track / Module | Security — CompTIA Security+ — [04 Security Operations](../../README.md) |
| Level | 2 Intermediate |
| Difficulty | Intermediate |
| Estimated time | 270 minutes |
| Platforms | VirtualBox, Hyper-V, VMware Workstation (the core exercise runs on any PC with Python) |
| Requirements | Python 3.10+; optional Velociraptor, WinPmem/AVML, Volatility 3 (free), Windows Server 2022 evaluation, nftables |
| Exam mapping | CompTIA Security+ SY0-801 — 4.1.a, 4.1.d, 4.7.a–h, 4.8.c, 4.8.d, 4.8.e |
| Validation status | Static review of the VM layer. All Python scripts were executed on the generated case and `containment.nft` passed `nft -c` while writing the lab; that output is real. Velociraptor, WinPmem and Volatility steps are not executed here and their output is representative |

> **Safety note.** This is a **simulation**. `make_case.py` replaces document copies with random bytes and writes a
> text note; it contains no encryption, no key and nothing that executes. Never download real ransomware samples.

## 1. Objective

- Detect and **scope** the impact: encrypted files (entropy), ransom note, affected hosts (4.7.a, 4.8.e).
- Build a **timeline** from endpoint, OS and network logs and tag attacker stages (4.8.c, 4.8.d, 4.7.f).
- **Contain** without destroying volatile evidence; eradicate and recover from a known-good baseline and a verified
  clean backup (4.7.a, 4.1.a, 4.1.d).
- Acquire evidence with hashes, **chain of custody** and legal hold; respect the order of volatility (4.7.h).
- **Threat hunt** for the same techniques elsewhere, find the **root cause** and run the lessons-learned meeting
  (4.7.e, 4.7.f, 4.7.g).
- Use the exercise as **training/testing** (tabletop then simulation) (4.7.b, 4.7.c, 4.7.d) and fix five injected faults.

## 2. Scenario

Monday 06:40 the help desk receives calls: files on the finance share end in `.locked` and a `README_RESTORE_FILES.txt`
appeared. FILE01 (10.0.110.55) holds the shares. You are the incident handler on duty. Management asks three questions
by 10:00: what happened, is it still happening, and when do we get the data back?

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Free option |
|---|---|---|---|---|
| Analyst PC | Runs the case scripts | Any OS with Python 3.10+ | — | Yes |
| FILE01 (optional) | Affected file server | Windows Server 2022 evaluation + Sysmon + Velociraptor client | 2 / 4 GB | Evaluation |
| SRV-APP01 (optional) | Lateral-movement target | Ubuntu Server 24.04 | 1 / 1 GB | Yes |
| DFIR01 (optional) | Velociraptor server, Volatility 3 | Ubuntu Server 24.04 | 2 / 4 GB | Yes |
| BKP01 (optional) | Immutable backup repository | Ubuntu Server 24.04 | 1 / 2 GB | Yes |
| FW01 (optional) | Containment | Ubuntu Server 24.04 (nftables) | 1 / 1 GB | Yes |

## 4. Topology

```mermaid
flowchart LR
    ATT["198.51.100.77<br/>external RDP"] -.->|"3389 (root cause)"| FW01["FW01<br/>containment.nft"]
    FW01 --- S110(("SERVERS 10.0.110.0/24"))
    S110 --- FILE01["FILE01 10.0.110.55<br/>shares D:\\Shares"]
    S110 --- APP["SRV-APP01 10.0.110.40"]
    FW01 --- S160(("SECOPS 10.0.160.0/24"))
    S160 --- DFIR01["DFIR01 10.0.160.50<br/>Velociraptor :8000"]
    S160 --- BKP01["BKP01 10.0.160.60<br/>immutable backups"]
    FILE01 -.->|"exfil 443"| EXF["203.0.113.200"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway |
|---|---|---|---|
| FW01 | ens4.110 / ens4.160 / wan | 10.0.110.1 / 10.0.160.1 / 203.0.113.1 | — |
| FILE01 | Ethernet0 | 10.0.110.55/24 | 10.0.110.1 |
| SRV-APP01 | ens3 | 10.0.110.40/24 | 10.0.110.1 |
| DFIR01 | ens3 | 10.0.160.50/24 | 10.0.160.1 |
| BKP01 | ens3 | 10.0.160.60/24 | 10.0.160.1 |

## 6. VLAN Table

| VLAN | Name | Subnet | Hosts | During containment |
|---|---|---|---|---|
| 110 | SERVERS | 10.0.110.0/24 | FILE01, SRV-APP01 | FILE01 isolated except to DFIR01 |
| 160 | SECOPS | 10.0.160.0/24 | DFIR01, BKP01 | Backup repository not reachable from VLAN 110 with admin rights |

## 7. Configuration Files

| File | Purpose |
|---|---|
| [scripts/make_case.py](scripts/make_case.py) | Builds the deterministic simulation case (share, backup + manifest, logs) |
| [scripts/entropy_scan.py](scripts/entropy_scan.py) | Finds likely encrypted files and notes |
| [scripts/timeline.py](scripts/timeline.py) | Timeline with stage tags from Windows/Sysmon-style JSON |
| [scripts/custody.py](scripts/custody.py) | Hash manifest, integrity verification, chain-of-custody log |
| [scripts/restore_verify.py](scripts/restore_verify.py) | Restore decision from a verified clean backup |
| [configs/final/containment.nft](configs/final/containment.nft) | FW01 isolation of FILE01 and blocking of attacker infrastructure |

## 8. Implementation Steps

**Task 1 — Preparation and tabletop (4.7.a, 4.7.b, 4.7.c)**

1. Before touching data, hold a 20-minute tabletop: roles (incident lead, scribe, communications, legal, IT ops),
   decision rights (who may isolate a production server or call law enforcement), contact list, evidence storage.
2. Note what the organisation should already have: IR plan, playbook for ransomware, offline contact list, tested backups.

**Task 2 — Detection and analysis (4.7.a, 4.8.e)**

1. `python3 scripts/make_case.py ./case` then `python3 scripts/entropy_scan.py ./case/share`.
2. Explain why random/encrypted data is close to 8 bits/byte and text is around 4; which file types would be false
   positives (ZIP, DOCX, JPEG, already-compressed media) and how file **metadata** (extension change, timestamps,
   owner) supports the finding.

**Task 3 — Timeline (4.8.c, 4.8.d, 4.7.f)**

1. `python3 scripts/timeline.py ./case/logs/events.jsonl` and `head ./case/logs/fw.log`.
2. Answer: first malicious event and source; account used; lateral movement; was data **exfiltrated** before
   encryption (double extortion)? Which events show **inhibit recovery** and **anti-forensics**?
3. Event 1104/1102 means part of the security log is missing — which other sources still cover that period
   (Sysmon forwarded to the SIEM, firewall log, EDR)?

**Task 4 — Containment with evidence preservation (4.7.a, 4.7.h)**

1. Load `configs/final/containment.nft` on FW01 (`sudo nft -c -f containment.nft && sudo nft -f containment.nft`).
   FILE01 stays powered on and reachable only from DFIR01.
2. Disable the `svc-backup` account and reset its password (lab 04-11 runbook), revoke its sessions.
3. Order of volatility: memory first (WinPmem via Velociraptor `Windows.Memory.Acquisition`), then running processes and
   network connections, then disk (`Windows.KapeFiles.Targets` collection), then logs and backups.

**Task 5 — Evidence handling (4.7.h)**

1. `python3 scripts/custody.py acquire ./case/share --case IR-2026-031 --handler analyst-1 --out share.manifest`.
2. `python3 scripts/custody.py verify ./case/share --manifest share.manifest` (integrity OK); change one byte in a file
   and verify again (mismatch); restore the file.
3. Legal hold: `python3 scripts/custody.py transfer --case IR-2026-031 --from analyst-1 --to legal-counsel --reason "legal hold"`.
   Discuss **preservation**, **e-discovery**, **reporting** obligations and why analysts work on copies.

**Task 6 — Eradication and recovery (4.1.a, 4.1.d)**

1. `python3 scripts/restore_verify.py ./case/share ./case/backup/2026-12-28`. Note that the backup set verifies against
   its manifest before anything is restored.
2. Rebuild FILE01 from the secure baseline (lab 04-01) rather than cleaning it; restore data only from the verified
   backup; rotate credentials touched by the attacker; check the backups were **immutable/offline** (the attacker
   deleted shadows and the catalog — why didn't that destroy BKP01?).

**Task 7 — Threat hunting (4.7.g)**

1. Hunt on other hosts for the same TTPs: Velociraptor hunts for `PSEXESVC` services, `rclone.exe`, `vssadmin delete
   shadows`, executables in `C:\Users\Public`, RDP logons from non-RFC 1918 addresses.
2. In the SIEM (lab 04-09) search the last 30 days for `svc-backup` logons from new sources.

**Task 8 — Root cause and lessons learned (4.7.e, 4.7.f, 4.7.a)**

1. Root cause (5 whys): RDP exposed to the Internet + service account with a weak password and interactive logon
   rights + no MFA. Contributing: backup operators group membership, no egress filtering for 443 from servers.
2. Write the lessons-learned record: what worked, what did not, actions with owners and dates (close RDP, MFA for
   remote access, deny interactive logon for service accounts, egress allow list for servers, alert on 1102 and on
   `vssadmin delete shadows`).

## 9. Verification

| # | Success criterion | Evidence |
|---|---|---|
| 1 | 6 of 9 files flagged as encrypted, note identified | `entropy_scan.py` |
| 2 | Timeline answers: initial access 22:00 RDP from 198.51.100.77, exfiltration 22:41 to 203.0.113.200, encryption 23:40 | `timeline.py`, `fw.log` |
| 3 | Containment ruleset loads; FILE01 only reachable from DFIR01; host still running | `nft list table inet ir_containment` |
| 4 | Manifest created, tamper detected, custody log has acquire + transfer rows | `custody.py`, `custody-log.csv` |
| 5 | Restore list = 6 files from the verified backup; 2 intact | `restore_verify.py` |
| 6 | Hunt queries return no other affected host (or list them) | Velociraptor hunt results |
| 7 | Root cause and lessons-learned record with owners/dates | Document |
| 8 | Five faults in section 11 fixed | Answer key |

## 10. Expected Output

Real output while writing the lab:

```text
$ python3 scripts/make_case.py ./case
case created in ./case: 8 documents, 6 locked, 13 events
$ python3 scripts/entropy_scan.py ./case/share
 4.75  NOTE?      README_RESTORE_FILES.txt
 7.93  ENCRYPTED? sales/pipeline.txt.locked
 7.93  ENCRYPTED? sales/pricing.txt.locked
 4.09             projects/alpha/plan.txt
 7.94  ENCRYPTED? hr/handbook.txt.locked
 7.94  ENCRYPTED? finance/payroll-dec.txt.locked
 7.93  ENCRYPTED? finance/q4-budget.txt.locked
 7.93  ENCRYPTED? it/network-diagram.txt.locked
 4.07             it/runbook.txt
6/9 files above 7.5 bits/byte

$ python3 scripts/timeline.py ./case/logs/events.jsonl
22:00:00  FILE01    4624  initial access: external RDP logon   svc-backup from 198.51.100.77
22:03:00  FILE01       1  discovery                            whoami /all
22:09:00  FILE01       1  credential access / AD discovery     ad.exe -dc 10.0.110.10 -dump
22:15:00  SRV-APP01 4624  lateral movement (network logon)     svc-backup from 10.0.110.55
22:16:00  SRV-APP01 7045  lateral movement (PsExec service)    PSEXESVC
22:41:00  FILE01       3  exfiltration                         rclone.exe -> 203.0.113.200:443
23:35:00  FILE01       1  inhibit recovery                     vssadmin delete shadows /all /quiet
23:36:00  FILE01       1  inhibit recovery                     wbadmin delete catalog -quiet
23:37:00  FILE01    1104  log full (missing data!)             The security log is now full
23:38:00  FILE01    1102  defense evasion: log cleared         The audit log was cleared
23:40:00  FILE01       1  impact: encryption                   locker.exe --path D:\Shares
23:41:00  FILE01      11  impact: encryption                   D:\Shares\finance\q4-budget.txt.locked
23:46:00  FILE01      11  impact: ransom note                  D:\Shares\README_RESTORE_FILES.txt

$ head -1 ./case/logs/fw.log
Dec 28 22:41:00 fw01 kernel: FWD-ALLOW IN=ens4.110 OUT=wan SRC=10.0.110.55 DST=203.0.113.200 PROTO=TCP DPT=443 LEN=1419

$ python3 scripts/custody.py acquire ./case/share --case IR-2026-031 --handler analyst-1 --out share.manifest
9 files hashed; manifest share.manifest sha256 76ee19c967443d6ea95fc917c43176b303645876dbc090074cd157f096d5a039
$ python3 scripts/custody.py verify ./case/share --manifest share.manifest
integrity OK
$ echo tamper >> ./case/share/it/runbook.txt; python3 scripts/custody.py verify ./case/share --manifest share.manifest
MISMATCH it/runbook.txt
1 file(s) changed or missing

$ python3 scripts/restore_verify.py ./case/share ./case/backup/2026-12-28     # on a fresh case
RESTORE         finance/payroll-dec.txt (live copy missing; .locked present)
RESTORE         finance/q4-budget.txt (live copy missing; .locked present)
RESTORE         hr/handbook.txt (live copy missing; .locked present)
RESTORE         it/network-diagram.txt (live copy missing; .locked present)
RESTORE         sales/pipeline.txt (live copy missing; .locked present)
RESTORE         sales/pricing.txt (live copy missing; .locked present)
2 intact, 6 to restore from backup set 2026-12-28
```

The case is deterministic: regenerating it produced the same manifest hash in testing.

## 11. Troubleshooting Scenarios

| # | Fault to inject | Symptom |
|---|---|---|
| T1 | First responder shuts FILE01 down "to stop the encryption" | Memory evidence (process, keys, network connections) is gone |
| T2 | Analyst runs `entropy_scan.py` and edits files directly on the original evidence | Later `custody.py verify` reports mismatches; evidence integrity questioned |
| T3 | Restore from the backup set of 2026-12-29 (taken after encryption) | Restored files are `.locked` copies; `restore_verify.py` shows nothing intact |
| T4 | Containment rule order changed so `ip saddr 10.0.110.55 ... drop` comes before the collector allow | Velociraptor client loses its connection; no collection possible |
| T5 | Timeline built in local time on one source and UTC on another | Exfiltration appears to happen after encryption; wrong conclusions in the report |

<details><summary>Answer key</summary>

| # | Diagnosis | Root cause | Fix / lesson |
|---|---|---|---|
| T1 | IR log, host state | Order of volatility ignored | Isolate at the network, keep the host running, acquire memory first (unless the playbook says otherwise for safety) |
| T2 | Manifest mismatch | Working on originals | Acquire, hash, then work on copies; document every action |
| T3 | Backup timestamps vs timeline; manifest | Backup not verified clean | Choose the last backup before the earliest malicious activity; verify before restoring |
| T4 | `nft list table inet ir_containment`, counters | nftables evaluates rules in order | Put specific allows before the broad drop; test with counters |
| T5 | Compare event timestamps for the same action | Time-zone mismatch | Normalise to UTC; note each source's time zone and clock offset |

</details>

## 12. Final Solution

The incident is scoped to FILE01 (6 encrypted files, ransom note) with lateral movement to SRV-APP01 and 30 minutes of
exfiltration to 203.0.113.200. FILE01 was isolated at FW01 while running; memory, triage collection and logs were
acquired, hashed and logged in the chain of custody, then placed under legal hold. FILE01 was rebuilt from the secure
baseline, data restored from the verified 2026-12-28 immutable backup, the abused service account disabled and all
touched credentials rotated. Hunts found no other host with the same TTPs. Root cause: Internet-exposed RDP plus a weak,
over-privileged service account without MFA. Lessons-learned actions have owners and dates. Files:
[scripts](scripts), [configs/final](configs/final).

## 13. Lessons Learned

- Contain at the network and preserve memory; shutting down destroys evidence.
- Hash first, then analyse copies; the custody log makes evidence usable later.
- Ransomware now usually includes exfiltration — restoring files does not end the incident.
- Backups count only if they are immutable or offline and restores are tested.
- The root cause is usually an exposed service and a weak identity, not the encryptor.

## 14. Cleanup and Reset

1. Delete the generated `./case` folder, `share.manifest` and `custody-log.csv` (synthetic data only).
2. FW01: `sudo nft delete table inet ir_containment`.
3. FILE01/SRV-APP01: revert to clean checkpoints; re-enable `svc-backup` only if the lab needs it.
4. DFIR01: delete the lab collections and hunts in Velociraptor.
