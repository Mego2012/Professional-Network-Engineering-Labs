# Lab 05-05-06 — DSRM Authoritative Recovery Incident: Tombstones Without Recycle Bin, Back-Link LDF Import, Attribute Damage, Unknown DSRM Password and a Blocked Partner

| Item | Value |
|---|---|
| Lab ID | `win-lab-05-05-06-dsrm-authoritative-recovery-incident` |
| Track / Module | Windows Server — [05-05 Backup and Disaster Recovery](../../README.md) |
| Level | 3 Advanced (lab.yaml `level: advanced`) — six injected problems, answer key, measurable criteria |
| Difficulty | Expert |
| Estimated time | 210 minutes |
| Platforms | Hyper-V, VMware Workstation or VirtualBox (2 VMs) |
| Requirements | Lab forest **without** the AD Recycle Bin enabled; backup disk on DC01 — section 3 |
| Exam mapping | AZ-802 7.3.a, 7.3.b (confirm on learn.microsoft.com) |
| Scope | Modern — Windows Server 2025 AD DS |
| Validation status | Static review — not executed on a hypervisor; outputs are representative |

## 1. Objective

- Decide between Recycle Bin, non-authoritative and **authoritative** restore per problem, and in which order.
- Recover the DSRM password while the DC is still online, boot into **DSRM**, restore system state and mark subtrees authoritative with `ntdsutil`.
- Restore group memberships of groups **outside** the restored subtree with the generated LDF file.
- Restore an object deleted after the Recycle Bin was enabled, and make sure every DC receives the recovery.

### Success criteria (measurable)

| # | Criterion | Evidence |
|---|---|---|
| S1 | 15 Legal users back with their original SIDs (compare `C:\Lab\before.csv`) on **both** DCs | `Get-ADUser -Server DC02` |
| S2 | `GG-Legal-Approvers` has 15 members | `Get-ADGroupMember` |
| S3 | All Sales users have `Department Sales` and `Manager sales.mgr` | `Get-ADUser -Properties Department, Manager` |
| S4 | `hr.alex` restored with original SID | Restore + compare |
| S5 | DC01 boots normally (no `safeboot` in BCD); DSRM password known, documented and stored (LAPS or vault) | `bcdedit /enum {current}` |
| S6 | `repadmin /options DC02` shows no `DISABLE_INBOUND_REPL`; `repadmin /replsummary` 0 failures | Output |

## 2. Scenario

A legacy forest was never given the Recycle Bin. On Friday a script deleted the Legal OU and overwrote Sales
attributes. Over the weekend someone enabled the Recycle Bin "to help", deleted a wrong account in HR, and turned off
inbound replication on DC02 "so the damage cannot spread". Nobody knows the DSRM password. You have Friday 06:00's
system state backup of DC01.

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| DC01 | DC, PDC emulator, Windows Server Backup, E: 30 GB | Windows Server 2025 evaluation | 1 |
| DC02 | DC | Windows Server 2025 evaluation (Server Core) | 1 |

**Requirements (lab.yaml `requirements`):**

- A lab forest in which the AD Recycle Bin is **not** yet enabled (new forest, or a checkpoint from before enabling it).
- Windows Server 2025 evaluation (180-day, free) x2; Windows Server Backup on DC01, backup disk E: (30 GB).
- Hypervisor: Hyper-V, VMware Workstation or VirtualBox. Console access to DC01 (DSRM has no network logon for domain accounts).

## 4. Topology

```mermaid
flowchart LR
    DC1["DC01 10.0.100.10<br/>system state backup on E:"] <-- "AD replication" --> DC2["DC02 10.0.100.11<br/>inbound disabled?"]
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | DNS |
|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.11, 127.0.0.1 |
| DC02 | Ethernet | 10.0.100.11/24 | 10.0.100.10, 127.0.0.1 |

## 6. VLAN Table

Not applicable — one untagged segment.

## 7. Configuration Files

| File | Run on | Purpose |
|---|---|---|
| [scripts/Invoke-LabDsrmIncident.ps1](scripts/Invoke-LabDsrmIncident.ps1) | DC01 | `-Seed` (data + system state backup) and `-Fault F1,F3,F4,F5,F6` — **answer key**; `-WhatIf` |

## 8. Implementation Steps

### Task 1 — Seed and record

```powershell
.\Invoke-LabDsrmIncident.ps1 -Seed
New-Item C:\Lab -ItemType Directory -Force | Out-Null
Get-ADUser -Filter * -Properties Department, Manager | Select-Object SamAccountName, SID, Department, Manager | Export-Csv C:\Lab\before.csv -NoTypeInformation
wbadmin get versions
```

### Task 2 — Injection (partner)

`.\Invoke-LabDsrmIncident.ps1 -Fault F1,F3,F4,F5,F6` (F2 is the side effect of F1). Allow 15 minutes for replication.

### Task 3 — Assess and plan

Answer in writing before touching anything:

| Question | Evidence |
|---|---|
| Can the Legal users come back with `Restore-ADObject`? | `Get-ADObject -Filter 'isDeleted -eq $true' -IncludeDeletedObjects -Properties isRecycled, lastKnownParent` — objects deleted **before** the Recycle Bin are recycled tombstones without most attributes |
| Is the Sales damage a deletion? | No — attribute change; only an authoritative restore (or a scripted re-write from a record) brings old values back |
| Which DC will spread the recovery? | `repadmin /options DC02`; `repadmin /showrepl DC02` |
| Can you enter DSRM? | Is the DSRM password known? If not, reset it **now** while AD DS is online |
| What will the authoritative restore not fix? | Memberships of groups outside the restored subtree (back-links) → LDF; `hr.alex` deleted **after** the backup → Recycle Bin |

### Task 4 — Recover

```powershell
# 1 DSRM password (online, DC01)
ntdsutil "set dsrm password" "reset password on server null" q q          # prompts; then store it safely
# 2 replication path
repadmin /options DC02 -DISABLE_INBOUND_REPL
# 3 boot DC01 into DSRM
bcdedit /set safeboot dsrepair; Restart-Computer
# --- in DSRM, log on as .\Administrator with the DSRM password ---
wbadmin get versions
wbadmin start systemstaterecovery -version:<version> -quiet               # non-authoritative restore of the database
ntdsutil "activate instance ntds" "authoritative restore" "restore subtree OU=Legal,DC=corp,DC=example,DC=com" q q
ntdsutil "activate instance ntds" "authoritative restore" "restore subtree OU=Sales,DC=corp,DC=example,DC=com" q q
bcdedit /deletevalue safeboot; Restart-Computer
# --- normal boot ---
Get-ChildItem C:\Windows\System32\ar_*links*.ldf                           # file name printed by ntdsutil (path = current folder)
ldifde -i -k -f <ar_..._links_corp.example.com.ldf>
repadmin /syncall /AdeP
Get-ADObject -Filter 'SamAccountName -eq "hr.alex"' -IncludeDeletedObjects | Restore-ADObject
```

Answer the restore prompts (*Do you want to perform this authoritative restore?*) with *Yes*. `ntdsutil` raises the
version numbers of the restored objects (by 100000 per day since the backup by default) so they win against the
deleted/changed copies on DC02.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| S1 | `Get-ADUser -SearchBase 'OU=Legal,...' -Filter * -Server DC02` | 15 users, SIDs = before.csv |
| S2 | `Get-ADGroupMember GG-Legal-Approvers` | 15 |
| S3 | `Get-ADUser -SearchBase 'OU=Sales,...' -Filter * -Properties Department, Manager` | Sales / sales.mgr |
| S4 | `Get-ADUser hr.alex` | Exists, original SID |
| S5 | `bcdedit /enum {current}` | No `safeboot` line |
| S6 | `repadmin /options DC02`; `repadmin /replsummary` | No DISABLE_INBOUND_REPL; 0 failures |

## 10. Expected Output

```text
ntdsutil: authoritative restore
authoritative restore: restore subtree OU=Legal,DC=corp,DC=example,DC=com
Opening DIT database... Done.
The current time is 12-29-26 10:42.11.
Most recent database update occurred at 12-29-26 06:01.37.
Increasing attribute version numbers by 100000.
Counting records that need updating...
Records found: 0000000016
Done.
Found 16 records to update.
Updating records...
Records remaining: 0000000000
Done.
Successfully updated 16 records.
The following text file with a list of authoritatively restored objects has been created in the current working directory:
        ar_20261229-104212_objects.txt
One or more specified objects have back-links in this domain. The following LDIF files with link restore operations
have been created in the current working directory:
        ar_20261229-104212_links_corp.example.com.ldf
Authoritative Restore completed successfully.
```

## 11. Troubleshooting Scenarios

<details><summary>Answer key</summary>

| Problem | Why the obvious fix fails | Correct fix |
|---|---|---|
| F1 Legal OU deleted before Recycle Bin | Objects were tombstoned (attributes stripped); enabling the Recycle Bin later does not bring attributes back | System state restore in DSRM + authoritative restore of the subtree |
| F2 Approver memberships missing | Group is outside the restored subtree; restored users do not re-add themselves to it | Import the generated `ar_*_links_*.ldf` with `ldifde -i -k` after normal boot and replication |
| F3 Sales attributes overwritten | Not a deletion — Recycle Bin irrelevant; a non-authoritative restore would be overwritten by DC02 | Authoritative restore of `OU=Sales` (or specific objects); alternative: rewrite from an export if one exists |
| F4 Unknown DSRM password | Cannot log on in DSRM; once in DSRM it is too late to reset it from AD | Reset online with `ntdsutil "set dsrm password"`; manage it afterwards (Windows LAPS DSRM backup, lab 05-01-10) |
| F5 hr.alex deleted after the backup | Not in the backup's "deleted" state — the backup copy is older but authoritative restore of `CN=Users` would roll back other changes | `Restore-ADObject` from the Recycle Bin (now enabled) |
| F6 DC02 inbound replication disabled | Recovery never reaches DC02; users authenticating there still fail | `repadmin /options DC02 -DISABLE_INBOUND_REPL` before the restore |

</details>

## 12. Final Solution

DC01 restored from system state in DSRM with OU=Legal and OU=Sales marked authoritative; back-links imported from
the LDF file; `hr.alex` restored from the Recycle Bin; DC02 replicating inbound again; DC01 boots normally with a
known, managed DSRM password. S1–S6 met.

## 13. Lessons Learned

- Enable the Recycle Bin before you need it — it does not help with earlier deletions.
- Authoritative restore is per subtree/object and leaves back-links to the LDF file.
- Know the DSRM password before the incident; reset it online.
- "Stopping replication" to contain damage also stops the recovery.

## 14. Cleanup and Reset

```powershell
Remove-ADOrganizationalUnit 'OU=Legal,DC=corp,DC=example,DC=com' -Recursive -Confirm:$false   # after removing protection
Remove-ADOrganizationalUnit 'OU=Sales,DC=corp,DC=example,DC=com' -Recursive -Confirm:$false
Remove-ADGroup GG-Legal-Approvers -Confirm:$false; Remove-ADUser hr.alex -Confirm:$false
bcdedit /deletevalue safeboot 2>$null
```

The Recycle Bin cannot be disabled once enabled; revert both DCs to their pre-lab checkpoints for a full reset.
