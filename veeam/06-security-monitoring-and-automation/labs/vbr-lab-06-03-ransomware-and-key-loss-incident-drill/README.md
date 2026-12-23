# Lab 06-03 — Ransomware and Lost-Key Incident Drill: Malware Detection Triage, Backup Scans, Last Clean Point, Secure Restore and Enterprise Manager Key Recovery

**Scope:** Exam — VMCE+ (VBR v13, Enterprise Manager v13, Veeam ONE v13).

| Item | Value |
|---|---|
| Lab ID | `vbr-lab-06-03-ransomware-and-key-loss-incident-drill` |
| Track / Module | Veeam — [06 Security, Monitoring and Automation](../../README.md) |
| Level | 3 Advanced (lab.yaml `level: advanced`) — two timed security incidents with evidence, decisions and recovery |
| Difficulty | Expert |
| Estimated time | 240 minutes |
| Platforms | Hyper-V (nested), VMware Workstation, GNS3 (via tools/gns3_lab.py) |
| Requirements | VBR v13 with the free 30-day trial licence on VBR01 and VBR02 (backup scans need Enterprise or higher; password loss protection needs a paid licence); EM01 and the exported keyset from lab 06-02; Veeam ONE on MON01; Windows Server evaluation (180-day, free) |
| Exam mapping | VMCE+ 1.11 Malware detection and remediation; 1.15 Enterprise Manager; 1.12 Recover data; 1.14 Alerting; 1.10 Security concepts |
| Validation status | Static review — script checked with the PowerShell parser only; not executed |

## 1. Objective

- Recognise the malware detection signals in v13 (inline entropy analysis, guest index/file-system analysis, events, suspicious/infected restore points) and the alerts they raise in VBR and Veeam ONE.
- Triage with PowerShell: list events, list restore points with their malware status, scan a time range of backups with antivirus and **YARA**, and find the **last clean restore point**.
- Restore with **secure restore** and justify every "mark as clean" with evidence.
- Recover an encrypted backup whose password is lost by using **Enterprise Manager password loss protection** (request → EM response → key restore).
- Measure detection, decision and recovery times and write an incident record.

## 2. Scenario

Friday 16:40: Veeam ONE pages the security team — "possible ransomware activity" on APP01, and the evening backup
marked a restore point *Suspicious*. Targets: decision on the recovery point within **30 min** of the alert, APP01
running clean within **2 h**. On Monday, the DR team imports APP01's encrypted backup on another backup server
(VBR02); the person who knew the password has left. Target: backup readable on VBR02 within **1 h** without the
password.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| VBR01 | Production backup server, Defender for scans | Windows Server 2025 + VBR v13 (trial) | 4 / 8 GB | 1 |
| VBR02 | Second backup server that imports the encrypted backup | Windows Server 2025 evaluation + VBR v13 (trial), 150 GB data disk | 4 / 8 GB | 1 |
| EM01 | Enterprise Manager with password loss protection (labs 04-02, 06-02) | Windows Server 2025 evaluation | 2 / 8 GB | 1 |
| HV01 | Hyper-V host with APP01 | Windows Server 2025 Datacenter | 4 / 12 GB | 1 |
| MON01 | Veeam ONE alarms | Windows Server 2025 | 4 / 8 GB | 1 |
| DC01 | AD DS, DNS | Windows Server 2025 | 2 / 4 GB | 1 |
| LAB-SW | Server segment | Hyper-V private switch | — | 1 |

The ransomware is a **simulation**: the lab script `New-LabShareData.ps1 -Action Encrypt` (lab 03-02) overwrites and
renames test files only under a folder you choose. Never use real malware. For the antivirus test file use the EICAR
text from its publisher.

## 4. Topology

```mermaid
flowchart LR
    subgraph SEG["LAB-SW — 10.0.100.0/24"]
        HV01["HV01 10.0.100.41<br/>APP01 (attacked)"]
        VBR01["VBR01 10.0.100.40<br/>malware detection, scans,<br/>secure restore"]
        MON01["MON01 10.0.100.42<br/>alarms"]
        EM01["EM01 10.0.100.44<br/>key management"]
        VBR02["VBR02 10.0.100.39<br/>imports encrypted backup"]
        DC01["DC01 10.0.100.10"]
    end
    VBR01 -- "backup + inline scan" --> HV01
    MON01 -- "alarm" --> VBR01
    VBR02 -- "1. request" --> EM01
    EM01 -- "2. response (only for VBR02)" --> VBR02
    VBR02 -- "Ethernet - LAB-SW:port20" --- SEG
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 |
| VBR02 | Ethernet | 10.0.100.39/24 | 10.0.100.1 | 10.0.100.10 |
| VBR01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 | 10.0.100.10 |
| HV01 | Ethernet | 10.0.100.41/24 | 10.0.100.1 | 10.0.100.10 |
| MON01 | Ethernet | 10.0.100.42/24 | 10.0.100.1 | 10.0.100.10 |
| EM01 | Ethernet | 10.0.100.44/24 | 10.0.100.1 | 10.0.100.10 |
| APP01 (nested) | Ethernet | 10.0.100.51/24 | 10.0.100.1 | 10.0.100.10 |

## 6. VLAN Table

Not applicable — single untagged server segment.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/Invoke-VbrIncidentTriage.ps1](scripts/Invoke-VbrIncidentTriage.ps1) | VBR01 | Events, restore point malware status, `Start-VBRScanBackup`, mark clean (with confirmation); CSV evidence |
| [../../../03-backup-jobs-and-agents/labs/vbr-lab-03-02-file-server-agent-and-file-share-backup/scripts/New-LabShareData.ps1](../../../03-backup-jobs-and-agents/labs/vbr-lab-03-02-file-server-agent-and-file-share-backup/scripts/New-LabShareData.ps1) | APP01 | Seeds test data and **simulates** encryption (`-Action Encrypt`) |

## 8. Implementation Steps

### Part A — Preparation (not timed)

1. VBR01 *Menu → Malware Detection*: enable **encryption detection** (inline entropy analysis) and **file indexing
   based detection** (suspicious files and extensions), notify on detection; `BJ-ENC-EM` must have guest indexing on
   for APP01. Place a simple YARA rule `LabRansomNote.yara` (matches the text `LAB SIMULATION - files were encrypted`)
   in the YARA rules folder of VBR01 (path shown in the Help Center for your version).
2. On APP01 seed data: `.\New-LabShareData.ps1 -Action Seed -Root C:\LabData -ManifestPath C:\LabManifest\app01.csv`
   (copy the manifest to VBR01 as well). Run `BJ-ENC-EM` twice to get clean points.

### Part B — Incident 1: ransomware (timed)

3. **T0:** on APP01 `.\New-LabShareData.ps1 -Action Encrypt -Root C:\LabData -Count 1500 -ManifestPath C:\LabManifest\app01.csv`,
   then put the EICAR test file into `C:\LabData` (disable Defender real-time protection on APP01 for the lab only).
   Run `BJ-ENC-EM` (the "evening backup"). Note the times.
4. **Alert:** record when the VBR event and the Veeam ONE email arrive (lab 06-02 script `-Action Report`).
5. **Contain:** disconnect APP01's vNIC; **disable** `BJ-ENC-EM` so new points do not push clean ones out of retention.
6. **Triage on VBR01:**

```powershell
.\Invoke-VbrIncidentTriage.ps1 -Action Events -Machine APP01
.\Invoke-VbrIncidentTriage.ps1 -Action Points -Machine APP01
.\Invoke-VbrIncidentTriage.ps1 -Action Scan -Machine APP01 -ScanMode AllInInterval -FromTime (Get-Date).AddDays(-2) -ToTime (Get-Date) -YaraRule 'LabRansomNote.yara'
# after the scan session finishes:
.\Invoke-VbrIncidentTriage.ps1 -Action Points -Machine APP01
```

7. **Decide (≤ 30 min after the alert):** the recovery point = newest point with status *Clean* **and** created before
   T0. Write the decision and evidence (events CSV, points CSV, scan session result) in the incident record.
8. **Recover:** *Entire VM restore* of APP01 from the chosen point to the original location with **secure restore**
   (scan the machine before restore; action on detection: abort, or restore with network disconnected). Bring it
   online, then verify data with `New-LabShareData.ps1 -Action Verify -Root C:\LabData -ManifestPath C:\LabManifest\app01.csv`
   (`Missing = 0`, `RansomArtifacts = 0`). Re-enable `BJ-ENC-EM` and run an **active full**.
9. **Mark clean only with evidence:** if a point was flagged *Suspicious* by a false positive (for example a large
   legitimate compression job you can prove), mark it clean with
   `-Action MarkClean -RestorePointId <id>` (you must confirm) and document why. Do **not** mark the attacked point clean.

### Part C — Incident 2: encrypted backup without password (timed)

10. **Preparation:** add VBR02 to EM01 (*Configuration → Backup Servers → Add*) and collect data — the key restore
    request is signed by the requesting server and EM must know its public key.
11. **T0:** copy the `BJ-ENC-EM` backup folder (`.vbk`, `.vib`, `.vbm`) from `LAB-REPO-01` to `E:\Imported` on VBR02;
    add `E:\Imported` as a repository and **Rescan** (or *Home → Import backup*). The backup appears under
    *Backups → Disk (Encrypted)*.
12. Select it → **Specify Password** → **I have lost the password** → the *Encryption Key Restore* wizard shows a
    **request**; save it to a text file and send it to the EM administrator.
13. On EM01 *Configuration → Settings → Key Management → Password Recovery*: paste the request, generate the
    **response**, send it back.
14. On VBR02 paste the response in the wizard → Finish. Restore one guest file from the backup and compare its hash
    with the manifest. Record the time from T0.
15. **What-if:** import the keyset PEM exported in lab 06-02 into a *fresh* EM installation (optional) and explain why
    without that file the request could not be served.

### Part D — Report

16. Incident record per part: timeline (T0, alert, contain, decision, recovered), evidence files, chosen restore
    point and why, what was marked clean and why, targets met or missed, one improvement each.

## 9. Verification

| # | Criterion | Target | Check |
|---|---|---|---|
| 1 | Detection event and alert for APP01 | Alert ≤ 10 min after the backup | VBR event; Veeam ONE email |
| 2 | Scan session over the interval finished; YARA hit on the attacked point | — | Console *History*; `-Action Points` |
| 3 | Recovery point decision documented | ≤ 30 min after the alert | Incident record |
| 4 | APP01 restored clean | ≤ 2 h after T0; `Missing = 0`, `RansomArtifacts = 0` | `New-LabShareData.ps1 -Action Verify` |
| 5 | Attacked point not marked clean; any mark-clean justified | — | `-Action Points` CSV + record |
| 6 | Encrypted backup readable on VBR02 without password | ≤ 1 h after import | File restored, hash matches |

## 10. Expected Output

Representative output.

```text
PS C:\Drill> .\Invoke-VbrIncidentTriage.ps1 -Action Points -Machine APP01

Name  CreationDate         Status     Id                                   BackupId
----  ------------         ------     --                                   --------
APP01 22/12/2026 16:52:10  Infected   7b0c...                              2f41...
APP01 22/12/2026 12:00:31  Clean      58aa...                              2f41...
APP01 21/12/2026 22:00:12  Clean      c913...                              2f41...
Newest CLEAN point: 22/12/2026 12:00:31 (Id 58aa...)
```

## 11. Troubleshooting Scenarios

### Fault A — No suspicious marking although files were encrypted

- **Break it:** disable guest indexing for APP01 in `BJ-ENC-EM` and keep the encrypted data volume small.
- **Symptoms:** the backup is green, no malware event.
- **Diagnose:** malware detection settings; job guest processing; size of changed data vs thresholds.
- **Fix:** enable indexing-based detection and run a YARA/antivirus scan of the range. Lesson: detection is probabilistic — scheduled scans (or SureBackup content scans, lab 04-02) add certainty.

### Fault B — Scan cannot run

- **Break it:** run `-Action Scan` with a Community Edition licence, or with a YARA rule name that is not in the rules folder.
- **Symptoms:** cmdlet error about edition, or scan session fails for the rule.
- **Fix:** trial/Enterprise licence; put the rule file in the configured folder and use its file name.

### Fault C — Enterprise Manager cannot serve the request

- **Break it:** generate the request on VBR02 **before** adding VBR02 to EM01, or remove VBR01 from EM01 (its public key is deleted).
- **Symptoms:** *Password Recovery* fails: no matching key.
- **Fix:** add the requesting server to the same EM; never remove backup servers or old keysets while their encrypted backups exist; keep the exported PEM offline.

## 12. Final Solution

- Malware detection (entropy + index), YARA rule, Veeam ONE routing in place; evidence CSVs from [Invoke-VbrIncidentTriage.ps1](scripts/Invoke-VbrIncidentTriage.ps1).
- APP01 restored with secure restore from the last clean point before T0; active full taken; only justified points marked clean.
- Encrypted backup unlocked on VBR02 through EM password loss protection (request/response).
- Incident records with measured times and improvements.

## 13. Lessons Learned

- "Suspicious" is a signal, not a verdict: confirm with scans, decide with timestamps, and never mark clean without evidence.
- Pause jobs of a compromised machine, or retention may push the clean points out.
- Secure restore prevents re-infecting production from a backup that contains the malware.
- Encryption without Enterprise Manager key protection (or KMS) turns a lost password into lost data; EM keys only help if the server, keyset and timing prerequisites were met before the incident.

## 14. Cleanup and Reset

1. Re-enable Defender real-time protection on APP01 and delete the EICAR file and `C:\LabData` if not needed.
2. Make sure `BJ-ENC-EM` is enabled; delete the infected restore point only through normal retention (or delete the backup chain in the lab if you need space).
3. On VBR02 remove the imported backup (*Remove from configuration*) and `E:\Imported`; remove VBR02 from EM01 **only** after no encrypted backups from it are needed; shut down VBR02.
4. Keep the exported EM keyset PEM in the offline location; remove copies made during the drill.
5. Archive `C:\Drill\06-03` with the incident records, then delete it from VBR01.
