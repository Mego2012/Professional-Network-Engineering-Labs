# Lab 04-01-03 — Access-Denied Hunt: Protected ACLs, Orphaned Owners, Group Nesting, Share Layer, SMB Encryption and Access Auditing

| Item | Value |
|---|---|
| Lab ID | `win-lab-04-01-03-access-denied-hunt-acl-smb-audit` |
| Track / Module | Windows Server — [04-01 File Storage and Permissions](../../README.md) |
| Level | 3 Advanced (lab.yaml `level: advanced`) — six-fault file-access troubleshooting with audit evidence |
| Difficulty | Expert |
| Estimated time | 180 minutes |
| Platforms | GNS3, EVE-NG, CML (fits CML-Free: 5 nodes), Hyper-V or VMware Workstation |
| Requirements | Windows Server 2022/2025 evaluation (180-day, free) x2; Windows 11 Enterprise evaluation (90-day, free); Ubuntu Server 24.04 LTS with smbclient (free) — details in section 3 |
| Exam mapping | Modern: AZ-802 "Configure access to Windows Server file shares", "Configure SMB settings", "Troubleshoot storage", "Manage event logs" (confirm on learn.microsoft.com); Legacy: MCSA 70-740/70-744 |
| Scope | Modern — Windows Server 2022/2025, Windows 11, Samba client |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Turn on the evidence first: object-access auditing (SACL + audit policy) and read Security events 4656/4663 and 5145.
- Diagnose access failures layer by layer: **share permission → NTFS (owner, protection, ACEs) → group token → SMB transport requirements**.
- Repair a protected ACL that lost its group ACE, and a folder whose owner is an orphaned SID with administrators removed (`takeown`, `icacls /setowner`, `icacls /reset`).
- Fix a broken AGDLP chain and refresh the user's token instead of granting users directly.
- Handle an SMB encryption requirement that a legacy client cannot meet, and choose between weakening the server and upgrading the client.

## 2. Scenario

A contractor ran a "permission clean-up and migration" script on SRV-FS01 and on DC01 last night. This morning:

1. `Beta` gives "Access is denied" to **everyone**, including Domain Admins.
2. `proj.user1` gets "Access is denied" in `Alpha`; `Effective Access` looks wrong only on that folder.
3. The nightly reporting job on LNX01 (`svc-report`) fails with `NT_STATUS_ACCESS_DENIED` before it even lists `Reports`.
4. The security team asks *who* was denied *what* — but the Security log has no file-access events.

Restore access for the intended people only. Do not grant users directly, do not give Everyone Full Control, and do not leave encryption disabled server-wide.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | DC, DNS | Windows Server 2022/2025 | 2 / 4 GB | 1 |
| SRV-FS01 | File server, share `Projects` on `E:` | Windows Server 2022/2025 + 1 data VHDX (10 GB) | 2 / 4 GB | 1 |
| CL01 | Domain client (log on as `proj.user1`) | Windows 11 Pro/Enterprise | 2 / 4 GB | 1 |
| LNX01 | Legacy reporting job (`smbclient`) | Ubuntu Server 24.04 LTS | 1 / 1 GB | 1 |
| LAB-SW | Segment | Hyper-V private switch / unmanaged switch | — | 1 |

**Requirements (lab.yaml `requirements`):**

- Windows Server 2022 or 2025 evaluation (180-day, free from the Microsoft Evaluation Center) or licensed media, 2 VMs.
- Windows 11 Enterprise evaluation (90-day, free) or Windows 11 Pro/Enterprise licence.
- Ubuntu Server 22.04/24.04 LTS (free) with `smbclient` (Samba, free) as the legacy line-of-business client.
- Emulator or hypervisor: GNS3 2.2 (free), EVE-NG Community (free), CML 2.x (5 nodes, fits CML-Free), Hyper-V or VMware Workstation.

Bring the data disk online as `E:` (NTFS) before the baseline — lab [04-01-02](../win-lab-04-01-02-disks-fsrm-classification-smb-quic/README.md) shows the commands.

## 4. Topology

```text
                 LAB-SW 10.0.100.0/24
   ┌────────────┬──────┴───────┬──────────────┐
 DC01         SRV-FS01        CL01           LNX01
 .10          .40             .50            .60
 AD groups    \\srv-fs01\Projects (E:\Projects: Alpha, Beta, Reports)
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | — | 127.0.0.1 |
| SRV-FS01 | Ethernet | 10.0.100.40/24 | — | 10.0.100.10 |
| CL01 | Ethernet | 10.0.100.50/24 | — | 10.0.100.10 |
| LNX01 | ens3 | 10.0.100.60/24 | — | 10.0.100.10 (search `corp.example.com`) |

## 6. VLAN Table

| VLAN | Name | Subnet | Members |
|---|---|---|---|
| — (untagged) | LAB | 10.0.100.0/24 | All four VMs on LAB-SW |

## 7. Configuration Files

| File | Run on | Purpose |
|---|---|---|
| [scripts/Initialize-AclHuntBaseline.ps1](scripts/Initialize-AclHuntBaseline.ps1) | DC01 (`-Role DC`), SRV-FS01 (`-Role FileServer`) | Users, AGDLP groups, folders, protected root ACL, SACL, share, audit policy |
| [scripts/Invoke-AclHuntFault.ps1](scripts/Invoke-AclHuntFault.ps1) | SRV-FS01, DC01 (`-Fault All`) | Injects the faults of the local computer — **answer key, do not read before the hunt** |
| [scripts/Get-AclHuntReport.ps1](scripts/Get-AclHuntReport.ps1) | SRV-FS01 (elevated), CL01 (`-ClientOnly`) | Read-only evidence: owners, protection, ACEs, orphaned SIDs, share, SMB settings, audit policy, events |
| [scripts/test-legacy-smb.sh](scripts/test-legacy-smb.sh) | LNX01 | Reproduces the reporting job (SMB 2.1 pinned); `--modern` negotiates SMB 3 |

## 8. Implementation Steps

### 8.1 Build and baseline

1. Build DC01 (`corp.example.com`), join SRV-FS01 and CL01. On LNX01: `sudo apt-get install -y smbclient`.
2. Run the baseline and test the healthy state:

```powershell
# DC01 - prompts for the two user passwords
.\Initialize-AclHuntBaseline.ps1 -Role DC
# SRV-FS01
.\Initialize-AclHuntBaseline.ps1 -Role FileServer -WhatIf
.\Initialize-AclHuntBaseline.ps1 -Role FileServer
# CL01 as proj.user1
.\Get-AclHuntReport.ps1 -ClientOnly
```

```bash
# LNX01 - prompts for the svc-report password
./test-legacy-smb.sh
```

3. Checkpoint all VMs as `baseline`.

### 8.2 Inject the faults (instructor or partner)

```powershell
# SRV-FS01 and DC01
.\Invoke-AclHuntFault.ps1 -Fault All
```

Checkpoint as `faulted`.

### 8.3 Hunt — recommended order

1. **Evidence.** `auditpol /get /subcategory:"File System,File Share,Detailed File Share"` on SRV-FS01. Restore auditing, reproduce every symptom, then run `.\Get-AclHuntReport.ps1`.
2. **Share layer.** `Get-SmbShareAccess Projects` — who can even connect? 5145 failures name the share and the requested access.
3. **Owner / protection.** For `Beta` the report cannot even read the ACL. Take ownership as an administrator (`takeown /f E:\Projects\Beta /r /d y`), then decide: restore inheritance (`icacls E:\Projects\Beta /reset /t`) and set the owner back to Administrators.
4. **Protected ACL.** `Alpha` shows `Protected : True` and no `DL-Projects-*` ACEs — re-enable inheritance (`icacls E:\Projects\Alpha /inheritance:e`) instead of adding users.
5. **Group chain.** On DC01 `Get-ADGroupMember DL-Projects-Read`; on the client `whoami /groups` shows which groups the **token** holds. After fixing membership, log off/on (or `klist purge` for network logons) before retesting.
6. **Transport.** `./test-legacy-smb.sh` fails with access denied although NTFS and share are fine; compare with `./test-legacy-smb.sh --modern`. Check `Get-SmbShare Projects | fl EncryptData` and `Get-SmbServerConfiguration | fl RejectUnencryptedAccess` and the `Microsoft-Windows-SMBServer/Security` log.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Auditing | `auditpol /get /subcategory:"File System"` | Success and Failure |
| Share | `Get-SmbShareAccess Projects` | Authenticated Users Change, Administrators Full |
| Alpha | `icacls E:\Projects\Alpha` | Inherited `DL-Projects-Modify` / `DL-Projects-Read` ACEs |
| Beta | `Get-Acl E:\Projects\Beta \| fl Owner,AreAccessRulesProtected` | Owner `BUILTIN\Administrators`, not protected, no unresolved SID |
| Group chain | `Get-ADGroupMember DL-Projects-Read` | `G-Reporting` |
| Client | `.\Get-AclHuntReport.ps1 -ClientOnly` as `proj.user1` | All four paths `OK` |
| Legacy job | `./test-legacy-smb.sh --modern` (after the client decision) | Directory listing of `Reports` |
| Evidence | `Get-WinEvent -FilterHashtable @{LogName='Security';Id=5145}` | Failure events from the hunt period |

## 10. Expected Output

`Get-AclHuntReport.ps1` on SRV-FS01 while faults 1 and 2 are active (illustrative):

```text
Path      : E:\Projects\Alpha
Owner     : BUILTIN\Administrators
Protected : True
Aces      : NT AUTHORITY\SYSTEM Allow FullControl; BUILTIN\Administrators Allow FullControl

E:\Projects\Beta : cannot read ACL - Attempted to perform an unauthorized operation.
```

After `takeown` (before the reset):

```text
Path      : E:\Projects\Beta
Owner     : BUILTIN\Administrators
Protected : True
Aces      : S-1-5-21-1111111111-2222222222-3333333333-1005 [UNRESOLVED SID] Allow FullControl
```

LNX01 with the legacy pin while fault 5 is active:

```text
== 2026-01-12T07:05:11+00:00 listing //srv-fs01.corp.example.com/Projects/Reports as CORP/svc-report (--option=client max protocol=SMB2_10)
Password for [CORP\svc-report]:
tree connect failed: NT_STATUS_ACCESS_DENIED
smbclient failed (exit 1) - note the NT_STATUS code above
```

## 11. Troubleshooting Scenarios

| # | Symptom | Evidence | Root cause | Fix |
|---|---|---|---|---|
| 1 | `proj.user1` denied in `Alpha` only | `Protected : True`, no DL ACEs; 4656 failure for `proj.user1` | Inheritance removed without copying ACEs | `icacls E:\Projects\Alpha /inheritance:e` (then remove the redundant explicit ACEs) |
| 2 | Everyone, even admins, denied in `Beta` | ACL unreadable; after `takeown` owner/ACE is an unresolved `S-1-5-21-...` SID | Owner and sole ACE belong to a deleted account | `takeown /f ... /r /d y`, `icacls ... /reset /t`, `icacls ... /setowner Administrators /t` |
| 3 | `svc-report` denied everywhere on NTFS | `Get-ADGroupMember DL-Projects-Read` lacks `G-Reporting`; `whoami /groups` on a fresh logon | AGDLP chain broken | Re-add `G-Reporting`; new logon / `klist purge` |
| 4 | `svc-report` denied at connect, NTFS looks fine | `Get-SmbShareAccess` lists only `DL-Projects-Modify`; 5145 failure | Share permission restricted to the wrong group | Restore Authenticated Users Change (keep the real model in NTFS) |
| 5 | LNX01 `NT_STATUS_ACCESS_DENIED` at tree connect, Windows clients fine | Share `EncryptData True`, `RejectUnencryptedAccess True`; client pinned to SMB 2.1 | Encryption required, client cannot encrypt | Preferred: remove the SMB 2.1 pin (SMB 3 with encryption). Only if the client cannot be changed: a separate unencrypted share for that job, documented as an exception |
| 6 | No file-access events | `auditpol` shows No Auditing | Audit subcategories disabled | Re-enable File System / File Share / Detailed File Share (or enforce them by GPO advanced audit policy) |

## 12. Final Solution

Equal to the `baseline` checkpoint: share `Projects` with Authenticated Users Change and ABE; `E:\Projects` protected at the root with SYSTEM, Administrators, CREATOR OWNER and the two DL groups, every subfolder inheriting; owner `BUILTIN\Administrators`; `G-Projects → DL-Projects-Modify` and `G-Reporting → DL-Projects-Read`; auditing on; and the LNX01 job running with SMB 3 and encryption (`--modern`) while the share keeps `EncryptData`.

## 13. Lessons Learned

- Enable auditing first: 4656/4663 tell you the object and requested access, 5145 tells you the share-level check.
- "Access denied for admins" usually means ownership: administrators can always **take** ownership, then repair the ACL.
- Disabling inheritance without copying is the fastest way to lose a group ACE; `icacls /inheritance:e` and `/reset` are the clean repairs.
- Group changes only reach a user with a new token; check `whoami /groups`, not just AD.
- Share permissions are a second gate; keep them broad and put the model in NTFS.
- When security settings break a legacy client, fix the client or isolate it — do not weaken the whole server.

## 14. Cleanup and Reset

1. **Checkpoints (fastest).** Revert DC01, SRV-FS01, CL01 and LNX01 to `baseline` (or to the pre-lab checkpoint to remove everything).
2. **Without checkpoints (SRV-FS01).** `Remove-SmbShare -Name Projects -Force`; `Remove-Item E:\Projects -Recurse -Force` (take ownership first if fault 2 is still active);
   `Set-SmbServerConfiguration -RejectUnencryptedAccess $true -Force` is the default — leave it; disable the audit subcategories if not wanted:
   `auditpol /set /subcategory:"File System" /success:disable /failure:disable` (same for "File Share" and "Detailed File Share").
3. **DC01.** `Remove-ADUser proj.user1`, `Remove-ADUser svc-report`, remove the four groups and `OU=Lab Users` (clear "Protect object from accidental deletion" first) if no later lab uses them.
4. **LNX01.** Nothing persistent; optionally `sudo apt-get remove -y smbclient`.
