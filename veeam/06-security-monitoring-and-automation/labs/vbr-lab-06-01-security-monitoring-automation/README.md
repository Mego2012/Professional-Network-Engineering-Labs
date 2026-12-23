# Lab 06-01 — Securing, Monitoring and Automating Veeam Backup & Replication

**Scope:** Exam — VMCE+ (VBR v13 and Veeam ONE). MFA needs v12+, four-eyes authorization and malware detection need v12.1+.

| Item | Value |
|---|---|
| Lab ID | `vbr-lab-06-01-security-monitoring-automation` |
| Track / Module | Veeam — [06 Security, Monitoring and Automation](../../README.md) |
| Level | 1 Fundamentals (lab.yaml `level: fundamentals`) — security baseline, configuration backup, monitoring and scripting basics |
| Difficulty | Advanced |
| Estimated time | 210 minutes |
| Platforms | Hyper-V (nested), VMware Workstation, GNS3 (via tools/gns3_lab.py) |
| Requirements | VBR v13; Veeam ONE v13 (Community Edition or trial); Windows Server evaluation (180-day, free); TOTP app; lab SMTP relay |
| Exam mapping | VMCE+ — security and compliance, malware detection, Veeam ONE monitoring/reporting, configuration backup, automation |
| Validation status | Static review — scripts written against the Veeam PowerShell and REST references, not executed |

## 1. Objective

- Create two named administrators, enforce **MFA** and enable **four-eyes authorization**; give operators least-privilege roles.
- Run the Security & Compliance Analyzer and fix its findings.
- Enable malware detection and global email notifications.
- Deploy **Veeam ONE** on MON01, connect VBR01, configure alarms and a scheduled report.
- Configure an **encrypted configuration backup** to REPO02 and test a configuration restore (*Migrate*) into an isolated VM.
- Automate a daily health report with PowerShell and query jobs/sessions through the **REST API**.

## 2. Scenario

A penetration test found that one shared `Administrator` account could delete
every backup from the Veeam console, and that nobody would have noticed. The
CISO asks you to close these gaps, add monitoring that pages the on-call
engineer, prove the backup server itself can be rebuilt, and provide a daily
report the service desk can read.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM / Disk | Qty |
|---|---|---|---|---|
| VBR01 | Backup server (labs 01–04) | Windows Server 2025 + VBR v13 (v12.1+ works) | 4 / 8 GB | 1 |
| MON01 | Veeam ONE (server, web services, client) + VBR console for PowerShell; lab SMTP relay | Windows Server 2025 Standard, workgroup or management domain | 4 / 8 GB / 80 GB | 1 |
| REPO02 | Windows repository `REPO02-CFG` for configuration backups | Windows Server 2025, workgroup, 100 GB ReFS data disk | 2 / 4 GB | 1 |
| DC01 | AD DS / DNS | Windows Server 2025 | 2 / 4 GB | 1 |
| LAB-SW | Lab segment | Hyper-V private virtual switch | — | 1 |

An authenticator app (any TOTP app) on a phone is needed for MFA. For email
use the SMTP relay role on MON01 or any lab mail server (e.g. a Linux
container with an SMTP sink) — no real mailbox credentials are needed.

## 4. Topology

```mermaid
flowchart LR
    subgraph SEG["LAB-SW — 10.0.100.0/24"]
        DC01["DC01 10.0.100.10"]
        VBR01["VBR01 10.0.100.40<br/>MFA, four-eyes<br/>REST API 9419"]
        MON01["MON01 10.0.100.42<br/>Veeam ONE + console<br/>SMTP relay :25"]
        REPO02["REPO02 10.0.100.46<br/>REPO02-CFG (ReFS)"]
    end
    VBR01 == "configuration backup (.bco, encrypted)" ==> REPO02
    MON01 -- "Veeam ONE data collection" --> VBR01
    MON01 -- "PowerShell 9392 / REST 9419" --> VBR01
    VBR01 -- "email notifications SMTP 25" --> MON01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 |
| VBR01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 | 10.0.100.10 |
| MON01 | Ethernet | 10.0.100.42/24 | 10.0.100.1 | 10.0.100.10 |
| REPO02 | Ethernet | 10.0.100.46/24 | 10.0.100.1 | 10.0.100.10 |

DNS A records on DC01: `vbr01`, `mon01`, `repo02` in `corp.example.com`.

## 6. VLAN Table

Not applicable — single untagged segment. In production put VBR01, MON01 and repositories in a management/backup VLAN with an ACL that allows TCP 9392/9419 only from admin jump hosts and MON01.

## 7. Configuration Files

| Script | Runs on | Purpose |
|---|---|---|
| [scripts/Backup-VbrConfiguration.ps1](scripts/Backup-VbrConfiguration.ps1) | VBR01 | Inspect and start the configuration backup job, warn on local target, list `.bco` files |
| [scripts/Get-VbrHealthReport.ps1](scripts/Get-VbrHealthReport.ps1) | MON01 | HTML report: non-successful sessions, repositories, exposed ports of the backup server |
| [scripts/Invoke-VbrRestApiQuery.ps1](scripts/Invoke-VbrRestApiQuery.ps1) | MON01 (PowerShell 7) | OAuth2 token and read-only REST queries for jobs and sessions |

## 8. Implementation Steps

**Task 1 — Named administrators and roles.** On VBR01 create local accounts
`vbradmin1` and `vbradmin2` (passwords typed at the prompt:
`New-LocalUser vbradmin1 -Password (Read-Host -AsSecureString)`), and
`vbrviewer-svc` for automation. In the console (*main menu → Users and Roles*):
add both admins as **Veeam Backup Administrator**, `vbrviewer-svc` as
**Veeam Backup Viewer**, the service desk group as **Restore Operator**; remove
the built-in `BUILTIN\Administrators` entry once the named admins work.

**Task 2 — MFA and four-eyes.** *Users and Roles → Require two-factor
authentication*: each admin enrolls with a TOTP app at next logon. Exclude
`vbrviewer-svc` (service account) and document why. Enable **four-eyes
authorization** (needs ≥ 2 Backup Administrators). Enable auto log-off after
10 minutes.

**Task 3 — Security & Compliance Analyzer.** Run it from the main menu (*Best
Practices Analyzer* / *Security & Compliance*). Fix findings typical for this
lab (configuration backup encryption, unused services such as Remote Registry,
SMBv1, LLMNR/NetBIOS, WDigest, immutability) or note an accepted risk.

**Task 4 — Malware detection and notifications.** *Main menu → Malware
Detection*: enable inline encryption/entropy detection and file-system activity
analysis (indexing must be enabled in the jobs), and email on detection.
*Options → E-mail Settings*: SMTP server `mon01.corp.example.com:25`, from
`vbr01@corp.example.com`, to `backup-oncall@corp.example.com`, notify on
warning and failure, daily summary. *Send Test E-mail*.

**Task 5 — Configuration backup.**

1. Add REPO02 as a managed Windows server and create repository `REPO02-CFG` at `D:\VeeamConfigBackup`.
2. *Main menu → Configuration Backup*: enable, target `REPO02-CFG`, daily, keep 10,
   **Encrypt configuration backup** with a dedicated key (password stored in the vault).
3. Run and verify:

```powershell
.\Backup-VbrConfiguration.ps1 -Run -ExpectedPath '\\repo02.corp.example.com\D$\VeeamConfigBackup' -Verbose
```

4. **Restore test:** build an isolated VM `VBR-TEST` (not connected to LAB-SW,
   or on a separate switch), install the same VBR version, copy the newest
   `.bco`, run *Configuration Database Restore → Migrate*, supply the encryption
   password, and do **not** start jobs (disable them when prompted). Confirm jobs,
   credentials and repositories are present. Delete the VM afterwards.

**Task 6 — Veeam ONE.** Install Veeam ONE on MON01 (typical installation with
SQL Server Express for the lab). In the Veeam ONE client add VBR01 (*Data
Protection View → Add server*) with `vbrviewer-svc`-level rights as documented
for your version; review alarms (job failed, repository low space, suspicious
restore point / possible ransomware activity, immutability state), set
notification email, and schedule the *Protected VMs* and *RPO / restore point
compliance* reports weekly. Then run the PowerShell report:

```powershell
.\Get-VbrHealthReport.ps1 -VbrServer vbr01.corp.example.com -Verbose
```

**Task 7 — REST API.** On MON01 with PowerShell 7:

```powershell
.\Invoke-VbrRestApiQuery.ps1 -VbrServer vbr01.corp.example.com -ApiVersion '<value for your build>' -SkipCertificateCheck
```

Then import VBR01's certificate into MON01's *Trusted Root* store and run it
again **without** `-SkipCertificateCheck`.

## 9. Verification

| Check | Proves |
|---|---|
| Logon as `vbradmin1` asks for a TOTP code | MFA enforced |
| `vbradmin1` deletes a test backup → *pending approval*; `vbradmin2` approves/rejects | Four-eyes works |
| Analyzer all green or justified | Baseline hardened |
| Test email received on the SMTP relay | Notifications work |
| `Backup-VbrConfiguration.ps1` lists a fresh `.bco`; restore test shows jobs/credentials | Backup server recoverable, credentials included (encrypted) |
| Veeam ONE shows VBR01 jobs and alarms; report delivered | Monitoring and reporting |
| `Get-VbrHealthReport.ps1` HTML: 9392/9419 reachable from MON01 only as intended | Exposure documented |
| `Invoke-VbrRestApiQuery.ps1` lists jobs and sessions | REST automation works with least privilege |

## 10. Expected Output

Representative output.

```text
PS C:\Lab> .\Backup-VbrConfiguration.ps1 -Run -ExpectedPath '\\repo02.corp.example.com\D$\VeeamConfigBackup'
Name                                LastWriteTime        SizeMB
----                                -------------        ------
VBR01_2026-12-04_16-02.bco          2026-12-04 16:02:55     3.4
VBR01_2026-12-03_10-00.bco          2026-12-03 10:00:41     3.3
```

```text
PS C:\Lab> .\Get-VbrHealthReport.ps1
Report                                  ProblemSessions Repositories
------                                  --------------- ------------
C:\Lab\vbr-health-20261204.html                       1            4
```

```text
PS C:\Lab> .\Invoke-VbrRestApiQuery.ps1 -ApiVersion '1.1-rev0' -SkipCertificateCheck
name            type               isDisabled
----            ----               ----------
BJ-HV-AAP       HyperVBackup       False
BJ-HV-INFRA     HyperVBackup       False
BCJ-TO-HARDENED BackupCopy         False

name            sessionType state   result  creationTime
----            ----------- -----   ------  ------------
BJ-HV-AAP       BackupJob   Stopped Success 2026-12-04T22:00:04+01:00
```

Job type names in the REST output depend on the API version.

## 11. Troubleshooting Scenarios

### Fault A — Unencrypted configuration backup

- **Break it:** disable *Encrypt configuration backup*, run it, then perform the restore test (Task 5.4).
- **Symptoms:** the restore wizard warns that credentials are not included; after migration every job fails with credential errors; the Analyzer flags the setting.
- **Diagnose:** configuration backup settings; restore wizard summary; `Get-VBRCredentials` on the test server shows entries without usable passwords.
- **Root cause:** only encrypted configuration backups contain stored passwords.
- **Fix:** re-enable encryption, run a new configuration backup, store the key password in the vault and repeat the test.

### Fault B — Automation broken by MFA

- **Break it:** remove the MFA exclusion from `vbrviewer-svc`.
- **Symptoms:** `Get-VbrHealthReport.ps1` / REST token request fails to authenticate although the password is correct.
- **Diagnose:** console *Users and Roles* shows MFA required for the account; REST returns 401/400 on the token request.
- **Root cause:** non-interactive scripts cannot answer TOTP challenges.
- **Fix:** keep the exclusion **only** for the dedicated service account with the Backup Viewer role; restrict where it can log on from (firewall/ACL to MON01).

### Fault C — Wrong `x-api-version`

- **Break it:** run `Invoke-VbrRestApiQuery.ps1 -ApiVersion '9.9-rev0'`.
- **Symptoms:** HTTP 400 error mentioning the API version.
- **Fix:** use the value documented for your VBR build (shown in the Swagger UI on the server).

## 12. Final Solution

- Named admins with MFA, four-eyes, roles by least privilege, auto log-off; Analyzer baseline fixed.
- Malware detection enabled with email; global notifications via the SMTP relay on MON01.
- Encrypted daily configuration backup to `REPO02-CFG` with a quarterly restore test — [Backup-VbrConfiguration.ps1](scripts/Backup-VbrConfiguration.ps1).
- Veeam ONE on MON01 with alarms and weekly reports; daily PowerShell report — [Get-VbrHealthReport.ps1](scripts/Get-VbrHealthReport.ps1); REST automation — [Invoke-VbrRestApiQuery.ps1](scripts/Invoke-VbrRestApiQuery.ps1).

## 13. Lessons Learned

- The console is the keys to the kingdom: named accounts, MFA, four-eyes and network restrictions together make deletion attacks hard.
- An unencrypted configuration backup is half a backup — credentials are missing.
- Test the backup-server rebuild like any other restore.
- Monitoring must reach a human: alarms, email and a report someone actually reads.
- Automation accounts are a deliberate exception to MFA — scope them to read-only roles and known source hosts.

> **ملاحظة:** نسخة الإعدادات غير المشفّرة لا تحتوي على كلمات المرور المخزنة، لذا فعّل التشفير دائماً.

## 14. Cleanup and Reset

1. Keep MFA, four-eyes authorization and the encrypted configuration backup — they are the baseline for labs 06-02 and 06-03.
2. Remove the test users created for role checks and any temporary automation account; revoke their REST/API tokens.
3. To remove Veeam ONE: uninstall it from MON01 and delete its SQL Server database; delete `REPO02-CFG` only after copying the latest `.bco` file elsewhere.
4. Or revert VBR01, MON01 and REPO02 to their pre-lab checkpoints.
