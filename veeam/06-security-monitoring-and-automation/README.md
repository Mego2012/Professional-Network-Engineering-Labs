# Module 06 — Security, Monitoring and Automation

**Scope:** Exam — VMCE+ (Veeam Backup & Replication v13 and Veeam ONE). Legacy mapping: VMCE v12 (exam retired 2026-03-31).

The backup server is the most valuable target in the data center: whoever
controls it can delete every backup. This module hardens the backup server
(MFA, four-eyes authorization, roles, configuration backup), uses Veeam's
malware detection, monitors everything with notifications and **Veeam ONE**
(part of the VMCE+ scope), and automates routine work with the
`Veeam.Backup.PowerShell` module and the VBR REST API.

## Learning Objectives

- Enable MFA for console users and four-eyes authorization for destructive operations; assign VBR roles by least privilege.
- Explain Veeam malware detection (inline entropy analysis, file-system/index analysis, YARA/threat scans, suspicious/infected restore point marking) and the Incident API.
- Configure global email notifications and job-level notifications; describe SNMP and syslog forwarding.
- Describe Veeam ONE components, alarms, reports and dashboards relevant to backup operations.
- Configure and verify an encrypted configuration backup and describe the restore/migrate procedure for the backup server.
- Automate reports and checks with Veeam PowerShell and query the REST API with OAuth2 tokens without embedding secrets.
- Implement Veeam Backup Enterprise Manager: deployment, adding backup servers, roles and restore scope, reports, licensing and encryption key management with password-loss recovery.

## Exam Mapping

| Track | Objective area | Notes |
|---|---|---|
| **VMCE+** | 1.10 security concepts; 1.11 malware detection and remediation; 1.14 monitoring, reporting and alerting (Veeam ONE); 1.15 Enterprise Manager; configuration backup, automation | Confirm the current exam guide on veeam.com. |
| **Legacy — VMCE v12** (retired 2026-03-31) | Security best practices, configuration backup, monitoring | MFA arrived in v12; four-eyes authorization and malware detection in v12.1; v13 extends security defaults (check release notes). |

## Key Concepts

### 1. Securing access to the backup server

| Control | What it does | Version notes |
|---|---|---|
| **VBR roles** | Veeam Backup Administrator, Backup Operator, Restore Operator, Backup Viewer, Tape Operator (and others in newer versions, e.g. Security Administrator / Incident API Operator — check your version) | Assign to individual accounts or groups, never "Everyone" |
| **MFA** | TOTP (authenticator app) for console users; per-user enforcement; service accounts can be excluded for automation | v12+ |
| **Four-eyes authorization** | Deleting backups/repositories and changing users/roles requires approval by a second Backup Administrator | v12.1+; requires at least two administrators |
| **Auto log-off** | Idle console sessions closed | |
| **Workgroup / management domain** | Backup server outside production AD (Module 01) | Appliance in v13 enforces |
| **Security & Compliance Analyzer** | Built-in checklist of best practices (e.g. MFA enabled, immutability, config backup encrypted, services hardening) | v12+; run after every change |
| **Encryption** | Backups, traffic, configuration backup; Enterprise Manager key protection or KMS for password loss | |

```mermaid
sequenceDiagram
    participant A1 as Admin 1 (vbradmin1)
    participant VBR as Backup server
    participant A2 as Admin 2 (vbradmin2)
    A1->>VBR: Delete backup "BJ-HV-AAP" from disk
    VBR-->>A1: Request pending approval (four-eyes)
    VBR->>A2: Notification - pending request
    A2->>VBR: Approve / Reject (with MFA)
    VBR-->>A1: Operation executed only if approved
```

### 2. Malware detection and incident response

| Method | When | Result |
|---|---|---|
| **Inline scan** (entropy/encryption analysis of data blocks during backup) | Backup job run | Restore point marked **Suspicious**, event raised |
| **Guest index scan** (file-system activity: known ransomware extensions, mass renames/deletes, ransom notes) | After indexing | Suspicious marking |
| **Threat / YARA scan** of restore points | On demand, in SureBackup or secure restore | **Infected** / clean |
| **Antivirus scan** (secure restore) | Before restore | Abort or restore without network |
| **Incident API** | Security tools (EDR/XDR) report an incident to VBR | Marks machines, can trigger a backup ("quick backup") |
| Marking restore points clean | After investigation | Removes the flag |

A suspicious restore point is not deleted; it is labelled so that operators
choose the last **clean** point for recovery (*find last clean restore point*).
Combine with Veeam ONE alarms to page the security team.

### 3. Notifications

- **Global email** (*Options → E-mail Settings*): SMTP server (v12 adds OAuth
  2.0 for Microsoft 365/Google), sender, recipients, send on success/warning/
  failure, daily summary.
- **Job-level** notifications override or add recipients; send also to the
  application owner.
- **SNMP traps** and **syslog** (v12.1+) forward events to SIEM/monitoring.
- The Windows event log on the backup server (`Veeam Backup` log) carries
  events that any monitoring system can collect.

### 4. Veeam ONE

```mermaid
flowchart LR
    subgraph VONE["Veeam ONE server MON01"]
        COL["Collection service<br/>(data collectors)"]
        DB[("Veeam ONE database<br/>SQL Server")]
        WEB["Web client / Reporter<br/>Threat Center dashboard"]
        CL["Client (monitoring console)"]
        COL --> DB --> WEB
        DB --> CL
    end
    VBR["VBR01"] -- "backup data" --> COL
    HV["Hyper-V / vCenter"] -- "virtual infra metrics" --> COL
    WEB -- "email reports, alarms" --> OPS["Operations / Security / Auditors"]
```

| Area | Examples |
|---|---|
| **Alarms** | Job state, repository free space, RPO violation, suspicious/infected restore point, immutability changes, possible ransomware activity (CPU/disk patterns on VMs) |
| **Reports** | Protected VMs / unprotected VMs, RPO compliance, backup infrastructure audit, job history, capacity planning for repositories, immutability report |
| **Dashboards** | Data protection overview, **Threat Center** (security score, RPO anomalies, malware events) |
| **Business View** | Group VMs by business service/SLA for reporting |
| Remediation actions | Approve/run actions on alarms (e.g. retry job) |

Veeam ONE uses Microsoft SQL Server for its database (check v13 options) and
is licensed together with VBR in the Veeam Data Platform editions. VMCE+
covers deploying it, connecting VBR servers and using alarms and reports.

### 5. Configuration backup and backup-server recovery

| Setting | Recommendation |
|---|---|
| Schedule | Daily (default job *Backup Configuration Job*) |
| Target | A repository **not** on the backup server itself; ideally immutable/offsite |
| **Encryption** | Enable — without encryption the backup does **not** contain stored credentials and passwords, so a restore requires re-entering them all |
| Restore | Install VBR (same or newer version) on a new server → *Configuration Database Restore* wizard → **Restore** (same server) or **Migrate** (new server) → resync repositories, rescan |
| Test | Restore into an isolated lab VM once per quarter |

### 6. PowerShell and REST API

| Interface | Detail |
|---|---|
| `Veeam.Backup.PowerShell` | Module installed with the console (v11+ replaced the old snap-in); `Connect-VBRServer` to local or remote servers; hundreds of `*-VBR*` cmdlets |
| **REST API** | HTTPS on the backup server, TCP 9419; OAuth 2.0 token from `/api/oauth2/token` (password grant), then `Authorization: Bearer <token>`; every request needs the `x-api-version` header matching your VBR build; Swagger UI available on the server |
| Enterprise Manager REST API | Older, separate API (port 9398) mainly for multi-server and self-service scenarios |
| Secrets | `Get-Credential` / `Read-Host -AsSecureString` or a secret vault (e.g. `Microsoft.PowerShell.SecretManagement`); service accounts used for automation excluded from MFA must be tightly scoped |

### 7. Veeam Backup Enterprise Manager

Enterprise Manager (EM) is the optional web layer that **federates several backup servers**: one dashboard, job
control (start, stop, edit, clone), reports, licence distribution, file and application item search/restore,
self-service portals, and **encryption key management**.

| Topic | Detail (v13 Help Center) |
|---|---|
| Deployment | On Windows (IIS website, default HTTPS **9443**, REST API) or on Linux as part of the **Veeam Software Appliance** (select Enterprise Manager at installation); on the backup server or a dedicated machine; PostgreSQL or SQL Server configuration database |
| Backup servers | *Configuration → Backup Servers → Add*; EM must be the **same or newer** version than each server (v12.3+ supported). Windows EM connects to Windows servers on TCP 9392 (Kerberos, NTLM fallback for workgroup servers); Linux EM supports only **domain-joined** Windows backup servers (Kerberos) |
| Roles | **Portal Administrator** (full, default: local Administrators of the EM server and the installer), **Portal User** (restore scope + dashboards/jobs/reports + quick backup), **Restore Operator** (restore scope only); accounts can be users, groups or SAML external identities |
| Restore delegation | Restore scope per role (custom scope needs Enterprise Plus), allowed operations, **Self-Service File Restore Portal** `/selfrestore` for local administrators of Windows machines (Enterprise Plus) |
| Reports | Dashboard, job and policy statistics, **audit reports** (CSV of user operations per backup server) |
| Licensing | Install/update licence once in EM; it is distributed to the connected backup servers; monthly usage reports for rental licences |
| **Key management** | *Configuration → Settings → Key Management → Enable encryption password loss protection*. EM holds an **Enterprise Manager keyset** (public key encrypts storage keys on connected servers; private key decrypts them). Generate new keysets regularly, **activate**, set retention, **export to a PEM file** and keep it offline |

Password-loss recovery flow: on the backup server the **Encryption Key Restore** wizard (started from the encrypted
backup, e.g. after import, when the password is unknown) creates a **request** (RSA 2048); in EM *Key Management → Password Recovery* paste the
request; EM decrypts the storage keys with its private key and returns a **response** that only works on the requesting
backup server. Prerequisites: the backup was created **after** the server was connected to EM with password loss
protection enabled, and EM still has the matching keyset (removing a backup server from EM deletes its public key; a
new EM database without the imported keyset cannot help). Password loss protection needs a **paid licence** (not
Community Edition), and each backup server should be connected to **one** Enterprise Manager only.

## Configuration Reference

```powershell
Import-Module Veeam.Backup.PowerShell
Connect-VBRServer -Server localhost -Credential (Get-Credential)

# Configuration backup: inspect and run
Get-VBRConfigurationBackupJob | Format-List *      # property names vary by version
Start-VBRConfigurationBackupJob

# Failed/warning sessions in the last 24 h
Get-VBRBackupSession | Where-Object { $_.CreationTime -gt (Get-Date).AddDays(-1) -and $_.Result -ne 'Success' } |
    Select-Object JobName, Result, CreationTime

# REST API token (PowerShell 7) - password typed at the prompt, never stored
$cred = Get-Credential
$body = @{ grant_type = 'password'; username = $cred.UserName; password = $cred.GetNetworkCredential().Password }
$tok = Invoke-RestMethod -Method Post -Uri 'https://vbr01.corp.example.com:9419/api/oauth2/token' `
    -Headers @{ 'x-api-version' = '1.1-rev0' } -Body $body -ContentType 'application/x-www-form-urlencoded'
Invoke-RestMethod -Uri 'https://vbr01.corp.example.com:9419/api/v1/jobs' `
    -Headers @{ 'x-api-version' = '1.1-rev0'; Authorization = "Bearer $($tok.access_token)" }
```

Use the `x-api-version` value documented for your VBR build (it changes with
releases). MFA, four-eyes authorization, malware detection settings and email
notifications are configured in the console (*main menu → Options /
Users and Roles*).

## Verification Commands

| Check | Expect |
|---|---|
| Console *Users and Roles* | MFA enforced for all interactive users, ≥ 2 administrators, four-eyes enabled |
| *Security & Compliance Analyzer* | All checks passed or justified |
| `Get-VBRConfigurationBackupJob` | Enabled, encrypted, target not on backup server; last run Success |
| Test email (*Options → E-mail Settings → Send Test E-mail*) | Received |
| Veeam ONE web client | VBR01 connected, alarms visible, report delivered |
| REST call `/api/v1/jobs` | JSON list of jobs (HTTP 200) |
| Event Viewer *Applications and Services Logs → Veeam Backup* | Session and security events |

## Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| Configuration restore asks for every password | Configuration backup was not encrypted | Enable encryption; re-enter credentials after restore |
| Config backup warning "target is on backup server" | Target repository local to VBR | Use a remote/immutable repository |
| Automation script blocked after MFA enabled | Service account subject to MFA | Exclude the dedicated service account from MFA and restrict its role |
| REST API 400/401 | Missing/wrong `x-api-version`, expired token, wrong grant | Check version header, refresh token |
| REST API TLS error | Self-signed certificate not trusted | Import the backup server certificate into the client's trusted store |
| No email notifications | SMTP auth/TLS, OAuth consent, firewall on 587/25 | Test email, check SMTP logs |
| Veeam ONE shows no data for VBR | Data collection account lacks rights / server not added | Re-add VBR server with correct credentials |
| Restore points flagged suspicious after a big data change | Legitimate mass change (encryption at rest enabled, archive compression) | Investigate, then mark as clean |

## Knowledge Check

**Q1.** Which operations require approval when four-eyes authorization is enabled?

<details><summary>Answer</summary>

Destructive and security-relevant operations such as deleting backups or repositories and changing users/roles; a second Backup Administrator must approve. Requires at least two administrators.

</details>

**Q2.** Why must the configuration backup be encrypted?

<details><summary>Answer</summary>

Only encrypted configuration backups include stored credentials and passwords; unencrypted ones force you to re-enter all credentials after restore — and an unencrypted backup would expose sensitive data anyway.

</details>

**Q3.** What does a "Suspicious" restore point mean?

<details><summary>Answer</summary>

Malware detection (inline entropy analysis or index analysis) found indicators of ransomware/malware activity. The point is kept but flagged; operators pick the last clean point and investigate, then mark points clean if false positive.

</details>

**Q4.** What is the Incident API used for?

<details><summary>Answer</summary>

Security tools report a detected incident to VBR, which marks affected machines/restore points and can trigger backups.

</details>

**Q5.** Name three Veeam ONE alarms or reports useful to a backup administrator.

<details><summary>Answer</summary>

Repository free space alarm, job failure/RPO violation alarm, protected/unprotected VMs report, immutability report, possible ransomware activity alarm.

</details>

**Q6.** Which port and authentication does the VBR REST API use?

<details><summary>Answer</summary>

HTTPS TCP 9419 on the backup server; OAuth 2.0 bearer token obtained from `/api/oauth2/token`; every call needs the `x-api-version` header.

</details>

**Q7.** Restore vs migrate in the configuration database restore wizard?

<details><summary>Answer</summary>

Restore brings back the configuration to the same backup server (e.g. after DB corruption); migrate moves it to a new backup server (e.g. after server loss or platform change).

</details>

**Q8.** How should an automation script authenticate to VBR when MFA is enforced?

<details><summary>Answer</summary>

Use a dedicated service account excluded from MFA with the minimal role needed, credentials from a secure prompt or vault, and restrict where it can log on from.

</details>

## Labs

| Lab | Level | Description |
|---|---|---|
| [vbr-lab-06-01-security-monitoring-automation](labs/vbr-lab-06-01-security-monitoring-automation/README.md) | Fundamentals | MFA and four-eyes, malware detection, notifications, Veeam ONE, encrypted configuration backup with a restore test, PowerShell and REST automation |
| [vbr-lab-06-02-enterprise-manager-keys-and-veeam-one-alerting](labs/vbr-lab-06-02-enterprise-manager-keys-and-veeam-one-alerting/README.md) | Intermediate | Enterprise Manager password loss protection and keyset lifecycle, roles and audit reports; Veeam ONE alarm tuning and routing with measured alert latency |
| [vbr-lab-06-03-ransomware-and-key-loss-incident-drill](labs/vbr-lab-06-03-ransomware-and-key-loss-incident-drill/README.md) | Advanced | Timed incidents: malware triage, backup scans with YARA, last clean point, secure restore and evidence-based mark-clean; encrypted backup unlocked on another server with Enterprise Manager keys |

### References

- VBR User Guide — Security, MFA, Four-Eyes Authorization, Malware Detection, Configuration Backup and Restore: <https://helpcenter.veeam.com/docs/vbr/>
- Veeam PowerShell Reference: <https://helpcenter.veeam.com/docs/vbr/powershell/>
- VBR REST API Reference: <https://helpcenter.veeam.com/docs/vbr/rest/>
- Veeam ONE documentation: <https://helpcenter.veeam.com/docs/one/>

## ملخص بالعربية

خادم النسخ الاحتياطي هو الهدف الأهم للمهاجمين، لذا يجب تأمينه عبر **MFA**
لمستخدمي الكونسول، و**Four-eyes authorization** الذي يشترط موافقة مسؤول ثانٍ
على العمليات الخطرة مثل حذف النسخ، وتوزيع **الأدوار** بأقل صلاحيات، وتشغيل
Security & Compliance Analyzer. يكشف Veeam البرمجيات الخبيثة عبر **Inline
scan** لتحليل العشوائية أثناء النسخ، وتحليل فهرسة الملفات، وفحص YARA، ويضع علامة
Suspicious أو Infected على نقاط الاستعادة، ويستقبل البلاغات عبر **Incident API**.
تُرسل التنبيهات عبر البريد الإلكتروني وSNMP وsyslog، ويوفّر **Veeam ONE** مراقبة
وتنبيهات وتقارير (مثل RPO والمساحة والأجهزة غير المحمية) ولوحة Threat Center.
**Configuration backup** يجب أن يكون يومياً ومشفّراً وعلى مستودع خارج خادم
النسخ، ويُستعاد عبر معالج Restore أو Migrate. وللأتمتة تُستخدم وحدة
`Veeam.Backup.PowerShell` و**REST API** على المنفذ 9419 مع رمز OAuth وترويسة
`x-api-version`، مع إدخال كلمات المرور بشكل آمن دائماً.
