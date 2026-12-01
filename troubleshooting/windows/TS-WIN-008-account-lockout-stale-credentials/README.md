# TS-WIN-008 — User account locks out repeatedly every morning

| Item | Value |
|---|---|
| Domain | Windows security (account lockout / auditing) |
| Difficulty | Intermediate |
| Systems | DC01 (PDC emulator), DC02, CL07 (old desk PC), user CORP\jdoe |
| Related module | [Windows Server — Auditing and Event Logs](../../../windows-server/05-security-and-troubleshooting/04-auditing-and-event-logs/) |
| Validation status | Static review — not executed on a lab host |

## Scenario

```mermaid
sequenceDiagram
    participant CL7 as CL07 (task + saved credential, OLD password)
    participant DC2 as DC02 (authenticating DC)
    participant PDC as DC01 (PDC emulator)
    participant U as jdoe on LT-0150 (NEW password)
    CL7->>DC2: Logon with old password (every 15 min / reconnect)
    DC2->>PDC: Wrong password? Re-check against PDC (urgent forward)
    PDC-->>DC2: Bad password → badPwdCount++
    Note over PDC: 5th failure → account locked<br/>event 4740, Caller Computer: CL07
    U->>DC2: Logon with correct new password
    DC2-->>U: Account locked out
```

> **Ticket #7180 (5th this week):** "My account is locked again. I unlocked it at
> 08:05 and at 08:20 it was locked. I *know* my password — it was reset on Friday."

jdoe moved from desk PC CL07 to laptop LT-0150 two weeks ago; CL07 is still powered
on in the office.

## Symptoms

| Works | Does not work |
|---|---|
| The new password is accepted right after each unlock | Account `CORP\jdoe` locks within ~15 minutes of every unlock |
| Other users unaffected | Lockouts continue at night and on weekends (user not working) |
| | Helpdesk unlock count for jdoe: 23 in 5 days |

Lockouts while the user is not working prove an automated source.

## Diagnostic Commands

**1. Confirm lockout state and where bad attempts are counted.**

```text
PS C:\> Get-ADUser jdoe -Properties LockedOut, badPwdCount, lastBadPasswordAttempt, PasswordLastSet |
>> Select LockedOut, badPwdCount, lastBadPasswordAttempt, PasswordLastSet
LockedOut badPwdCount lastBadPasswordAttempt PasswordLastSet
--------- ----------- ---------------------- ---------------
     True           5 12/1/2026 8:19:47 AM   11/27/2026 4:12:03 PM
```

**2. Event 4740 on the PDC emulator names the caller computer.**

```powershell
$pdc = (Get-ADDomain).PDCEmulator
Get-WinEvent -ComputerName $pdc -FilterHashtable @{LogName='Security'; Id=4740; StartTime=(Get-Date).AddDays(-1)} |
    Where-Object { $_.Properties[0].Value -eq 'jdoe' } |
    Select TimeCreated, @{n='Caller';e={$_.Properties[1].Value}}
```

```text
TimeCreated           Caller
-----------           ------
12/1/2026 8:19:47 AM  CL07
12/1/2026 7:31:02 AM  CL07
11/30/2026 11:45:15 PM CL07
```

The helper [`fixed/Get-AccountLockoutSource.ps1`](fixed/Get-AccountLockoutSource.ps1)
automates this and lists badPwdCount per DC (the Microsoft *LockoutStatus* tool shows
the same).

**3. On CL07 — which process uses the old password? (event 4625)**

```text
PS C:\> .\Get-AccountLockoutSource.ps1 -SamAccountName jdoe -CallerComputer CL07
TimeCreated          LogonType ProcessName                       Status      SubStatus
-----------          --------- -----------                       ------      ---------
12/1/2026 8:15:00 AM 4         C:\Windows\System32\svchost.exe   0xC000006D  0xC000006A
12/1/2026 8:12:31 AM 3         -                                 0xC000006D  0xC000006A
```

- `0xC000006A` = wrong password (not unknown user, not expired).
- Logon type **4 (batch)** via svchost (Task Scheduler) every 15 minutes.
- Logon type **3 (network)**: SMB reconnection with a saved credential.

**4. Find the task and the saved credential.**

```text
PS C:\> Get-ScheduledTask -CimSession CL07 | Where-Object { $_.Principal.UserId -match 'jdoe' } |
>> Select TaskName, @{n='RunAs';e={$_.Principal.UserId}}, State
TaskName             RunAs      State
Finance-Report-Sync  CORP\jdoe  Ready

C:\(CL07, as jdoe)> cmdkey /list
    Target: Domain:target=srv-fs01.corp.example.com
    Type: Domain Password
    User: CORP\jdoe
```

## Root Cause Analysis

After the Friday reset, two artefacts on CL07 still held jdoe's **previous**
password: a scheduled task configured to run as jdoe (logon type 4 every 15 min) and a
Credential Manager entry for the file server used to reconnect drive F: (logon type 3).
Each failure increments badPwdCount on the PDC emulator; with the policy threshold of
5 attempts in 15 minutes, the account locks shortly after every unlock. The PDC
emulator's event 4740 identifies the *caller computer*, and that computer's 4625
events identify the *process*.

**Root cause:** stale credentials on CL07 (scheduled task + saved Windows credential)
retrying jdoe's old password — see
[`broken/CL07-Credential-State-Broken.md`](broken/CL07-Credential-State-Broken.md).

## Correction

Use [`fixed/Remove-StaleCredential.ps1`](fixed/Remove-StaleCredential.ps1) (fault
reproduction: [`broken/New-LabStaleCredentialTask.ps1`](broken/New-LabStaleCredentialTask.ps1)).

```diff
 CL07
-Scheduled task \Finance-Report-Sync  (RunAs CORP\jdoe, stored old password)
-Credential Manager: Domain:target=srv-fs01.corp.example.com (CORP\jdoe)
+Task re-implemented on SRV-APP01 under gMSA CORP\gmsa-finrpt$
+Drive F: mapped by GPO preference with the user's own logon token
 AD
+Unlock-ADAccount jdoe
```

Raising the lockout threshold or disabling lockout would hide the problem, not fix it.

## Verification

```powershell
Unlock-ADAccount -Identity jdoe
# 2 hours later:
Get-ADUser jdoe -Properties LockedOut, badPwdCount | Select LockedOut, badPwdCount   # False, 0
Get-WinEvent -ComputerName (Get-ADDomain).PDCEmulator -FilterHashtable @{LogName='Security'; Id=4740; StartTime=(Get-Date).AddHours(-2)} -ErrorAction SilentlyContinue |
    Where-Object { $_.Properties[0].Value -eq 'jdoe' }                                 # no output
Get-WinEvent -ComputerName CL07 -FilterHashtable @{LogName='Security'; Id=4625; StartTime=(Get-Date).AddHours(-2)} -ErrorAction SilentlyContinue |
    Where-Object { $_.Properties[5].Value -eq 'jdoe' }                                 # no output
```

## Lessons Learned

- Always start at the **PDC emulator's 4740** (caller computer), then the caller's
  **4625** (process, logon type).
- Never run scheduled tasks or services as personal accounts; use gMSAs.
- Include "remove saved credentials / reconfigure devices" in password-reset and
  device-handover procedures (also phones with mail profiles, VPN clients, mapped
  drives).
- Audit policy must include *Account Lockout* and *Logon* failure auditing on DCs and
  clients, and Security logs must be large enough to keep a few days.

> **ملاحظة:** الحدث 4740 على PDC Emulator يحدد الجهاز المسبب، والحدث 4625 على ذلك الجهاز يحدد العملية.
