# TS-VBR-002 — Application-aware processing fails on APP01 and FS01; SQL log keeps growing

| Item | Value |
|---|---|
| Domain | Backup and recovery (Veeam Backup & Replication) |
| Difficulty | Intermediate |
| Systems | VBR01, HV01, APP01 (SQL Server Express), FS01, DC01 — VBR v12/v13, Windows Server 2025 |
| Related lab | [Lab 03-01 — Hyper-V VM Backup with AAP, Agent and Backup Copy](../../../veeam/03-backup-jobs-and-agents/labs/vbr-lab-03-01-hyperv-and-agent-backup/README.md) |
| Related module | [Veeam 03 — Backup Jobs and Agents](../../../veeam/03-backup-jobs-and-agents/README.md) |
| Validation status | Static review — not executed on a lab host |

## Scenario

```mermaid
flowchart LR
    VBR01["VBR01 10.0.100.40<br/>job BJ-HV-AAP<br/>guest creds CORP\\svc-vbr-guest"]
    APP01["APP01 10.0.100.51<br/>SQL Server Express<br/>log disk L:"]
    FS01["FS01 10.0.100.52"]
    DC01["DC01 10.0.100.10<br/>password policy 90 days"]
    VBR01 -- "runtime process via ADMIN$ / RPC<br/>logon as svc-vbr-guest" --> APP01
    VBR01 -- "same" --> FS01
    APP01 -. "Kerberos/NTLM logon validation" .-> DC01
```

> **Ticket #8160 (DBA team):** "The transaction log of the OrdersDB database on
> APP01 grew from 2 GB to 38 GB this week and the L: drive is almost full. Did the
> backup stop truncating logs? Backup e-mails only say *Warning*."

## Symptoms

| Works | Does not work |
|---|---|
| `BJ-HV-AAP` creates restore points every night (status *Warning*) | Application-aware processing fails for APP01 and FS01 |
| VM-level restore of APP01/FS01 | SQL log backups (`.vlb`) stopped; SQL logs not truncated, log file grows |
| Other jobs using different credentials | FS01 guest file indexing missing for recent points |
| Interactive logon to APP01 with admin accounts | Restore points are crash-consistent only |

## Diagnostic Commands

**1. Job session details** (console, VM line of APP01 — representative)

```text
Failed to prepare guest for hot backup. Error: Failed to connect to guest OS via network:
  Logon failure: the specified account password has expired.
Processing APP01 Error: Application-aware processing skipped (Try application processing, but ignore failures)
Creating checkpoint (crash-consistent)
```

**2. Test the credentials from the job wizard** — *Edit job → Guest Processing → Test Now*:
`APP01: Failed — Logon failure`, `FS01: Failed — Logon failure`.

**3. Security log on APP01**

```text
PS C:\> Get-WinEvent -FilterHashtable @{LogName='Security'; Id=4625} -MaxEvents 1 | Format-List TimeCreated, Message
TimeCreated : 03.12.2026 22:00:11
Message     : An account failed to log on.
              Account Name:     svc-vbr-guest
              Account Domain:   CORP
              Failure Reason:   The specified account's password has expired.
              Status:           0xC000006E
              Sub Status:       0xC0000071
              Source Network Address: 10.0.100.40
```

`0xC0000071` = password expired.

**4. Account state in AD** (DC01)

```text
PS C:\> Get-ADUser svc-vbr-guest -Properties PasswordExpired, PasswordLastSet, PasswordNeverExpires |
>>   Select-Object Enabled, PasswordExpired, PasswordLastSet, PasswordNeverExpires
Enabled PasswordExpired PasswordLastSet     PasswordNeverExpires
------- --------------- ---------------     --------------------
   True            True 31.08.2026 09:12:40                False
```

Exported state: [broken/svc-vbr-guest-account.json](broken/svc-vbr-guest-account.json).

**5. VSS writers on APP01** (after the credentials are fixed, check the writer too)

```text
PS C:\> vssadmin list writers | Select-String -Context 0,4 'SqlServerWriter'
> Writer name: 'SqlServerWriter'
     Writer Id: {a65faa63-5ea8-4ebc-9dbd-a0c4db26912a}
     Writer Instance Id: {...}
     State: [8] Failed
     Last error: Non-retryable error
```

The lab script `Test-GuestVssReadiness.ps1` (lab 03-01) reports both findings in one table.

## Root Cause Analysis

The account `CORP\svc-vbr-guest` was created as a normal user and therefore
follows the domain's 90-day maximum password age. Its password expired on
2026-11-29. From that night the Veeam runtime process could not log on to any
guest (event 4625, sub-status `0xC0000071`). Because the job was set to *Try
application processing, but ignore failures*, VBR fell back to crash-consistent
checkpoints and reported only *Warning*; SQL log backup and truncation stopped,
and the OrdersDB log grew. Repeated aborted freeze attempts left
`SqlServerWriter` in state *Failed*, which would have broken the next backup even
with correct credentials.

## Correction

1. Reset the account password from a secure prompt and give service accounts a
   dedicated fine-grained password policy (rotated deliberately, not expiring by
   surprise): [fixed/Repair-VbrGuestAccount.ps1](fixed/Repair-VbrGuestAccount.ps1)
   ```powershell
   .\Repair-VbrGuestAccount.ps1 -ApplyFineGrainedPolicy
   ```
2. Update the password of `CORP\svc-vbr-guest` in Veeam **Credentials Manager** on VBR01.
3. Reset the VSS writer on APP01: `Restart-Service SQLWriter` (or restart the SQL
   Server VSS Writer service) and confirm `State: [1] Stable`.
4. In the job set APP01 to **Require successful processing** so a failure turns
   the job red instead of silently degrading; keep *Try* for FS01 if acceptable —
   [fixed/job-BJ-HV-AAP-guest-processing.json](fixed/job-BJ-HV-AAP-guest-processing.json).
5. Run the job; the first application-aware run truncates the logs. The DBA then
   shrinks the log file once (`DBCC SHRINKFILE`) if the space is needed back.
6. Consider a **gMSA** for guest processing (supported in VBR v12 and later —
   check requirements) to remove password handling entirely.

## Verification

| Check | Expected |
|---|---|
| *Guest Processing → Test Now* | APP01 and FS01 *Success* |
| Next job session | "Application-aware processing completed", "Truncating SQL Server transaction logs", result `Success` |
| SQL log backup sessions (job details) | New log backup every 15 minutes |
| `vssadmin list writers` on APP01 | `SqlServerWriter` Stable / No error |
| `DBCC SQLPERF(LOGSPACE)` | Log space used drops after log backup |
| Security log on APP01 | No new 4625 events for svc-vbr-guest |

## Lessons Learned

- Job status *Warning* can hide a serious loss of consistency; read warnings daily or alert on them (Veeam ONE).
- Service accounts need their own password policy (or a gMSA) and a rotation procedure that includes updating Credentials Manager.
- Use *Require successful processing* for databases where crash-consistent backups and stopped log truncation are unacceptable.
- After credential problems, always check VSS writer states — failed freezes leave writers in a failed state.

> **ملاحظة:** حالة Warning ليست نجاحاً؛ هنا كانت تعني أن النسخ لم تعد متسقة على مستوى التطبيق وأن سجلات SQL لم تعد تُقتطع.
