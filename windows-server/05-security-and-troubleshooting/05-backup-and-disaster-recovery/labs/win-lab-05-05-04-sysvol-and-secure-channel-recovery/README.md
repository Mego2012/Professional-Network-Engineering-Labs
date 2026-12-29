# Lab 05-05-04 — SYSVOL and Secure Channel Recovery Basics: GPO Backup and Restore, DFSR Non-Authoritative Resync, Dirty Shutdown Recovery and Trust Repair

| Item | Value |
|---|---|
| Lab ID | `win-lab-05-05-04-sysvol-and-secure-channel-recovery` |
| Track / Module | Windows Server — [05-05 Backup and Disaster Recovery](../../README.md) |
| Level | 1 Fundamentals (lab.yaml `level: fundamentals`) |
| Difficulty | Beginner |
| Estimated time | 140 minutes |
| Platforms | Hyper-V, VMware Workstation or VirtualBox (3 VMs) |
| Requirements | Windows Server 2025 evaluation x2, Windows 11 Enterprise evaluation — section 3 |
| Exam mapping | AZ-802 7.3.c, 7.3.g (confirm on learn.microsoft.com) |
| Scope | Modern — Windows Server 2025, DFSR-replicated SYSVOL |
| Validation status | Static review — not executed on a hypervisor; outputs are representative |

## 1. Objective

- Back up and restore a single GPO (both its AD part and its SYSVOL part).
- Perform a **non-authoritative** SYSVOL resync of one DC with the `msDFSR-Enabled` procedure and read the DFSR events.
- Recover DFSR replication after a **dirty shutdown** of a DC.
- Detect and repair a broken **secure channel** on a client without rejoining it.

## 2. Scenario

You are on the infrastructure team's on-call rota. Before your first shift you practise the four recovery tasks the
runbook says are "most common": a GPO someone broke, a DC whose SYSVOL is out of date, a DC that lost power, and a
client restored from an old checkpoint.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | DC, PDC emulator | Windows Server 2025 evaluation | 2 / 4 GB | 1 |
| DC02 | DC | Windows Server 2025 evaluation (Server Core) | 2 / 3 GB | 1 |
| CL01 | Domain member | Windows 11 Enterprise evaluation | 2 / 4 GB | 1 |

**Requirements (lab.yaml `requirements`):**

- Windows Server 2025 evaluation (180-day, free) x2; SYSVOL replicated by DFSR (default for new domains).
- Windows 11 Enterprise evaluation (free) as CL01 with a checkpoint named `old` taken **before** the lab (task 4 uses it).
- Hypervisor: Hyper-V, VMware Workstation or VirtualBox.

## 4. Topology

```mermaid
flowchart LR
    DC1["DC01 10.0.100.10<br/>PDC · SYSVOL source"] <-- "DFSR SYSVOL" --> DC2["DC02 10.0.100.11"]
    CL["CL01 10.0.100.50"] --- DC1
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | DNS |
|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.11, 127.0.0.1 |
| DC02 | Ethernet | 10.0.100.11/24 | 10.0.100.10, 127.0.0.1 |
| CL01 | Ethernet | 10.0.100.50/24 | 10.0.100.10, 10.0.100.11 |

## 6. VLAN Table

Not applicable — one untagged segment.

## 7. Configuration Files

| File | Run on | Purpose |
|---|---|---|
| [scripts/Invoke-LabSysvolResync.ps1](scripts/Invoke-LabSysvolResync.ps1) | DC01 | Step-by-step non-authoritative / authoritative SYSVOL resync with pauses for event checks; `-WhatIf` |

## 8. Implementation Steps

### Task 1 — GPO backup and restore

```powershell
New-GPO -Name 'Lab - Desktop Settings' | New-GPLink -Target 'DC=corp,DC=example,DC=com'
Set-GPRegistryValue -Name 'Lab - Desktop Settings' -Key 'HKCU\Software\Policies\Microsoft\Windows\Control Panel\Desktop' -ValueName ScreenSaveTimeOut -Type String -Value 600
New-Item C:\GPOBackup -ItemType Directory -Force | Out-Null
Backup-GPO -Name 'Lab - Desktop Settings' -Path C:\GPOBackup -Comment 'before change'
Set-GPRegistryValue -Name 'Lab - Desktop Settings' -Key 'HKCU\Software\Policies\Microsoft\Windows\Control Panel\Desktop' -ValueName ScreenSaveTimeOut -Type String -Value 60   # the "bad" change
Restore-GPO -Name 'Lab - Desktop Settings' -Path C:\GPOBackup
Get-GPRegistryValue -Name 'Lab - Desktop Settings' -Key 'HKCU\Software\Policies\Microsoft\Windows\Control Panel\Desktop'
```

`Restore-GPO` restores settings and SYSVOL content for an existing GPO; links are not part of a GPO backup (re-create
them if the GPO was deleted — then use `Import-GPO` into a new GPO or restore with the same GUID).

### Task 2 — Non-authoritative SYSVOL resync of DC02

Check health first:

```powershell
Get-WinEvent -ComputerName DC02 -LogName 'DFS Replication' -MaxEvents 10 | Select-Object TimeCreated, Id, Message
dfsrdiag replicationstate /member:DC02
```

Then run the procedure (it pauses for you to read events):

```powershell
.\Invoke-LabSysvolResync.ps1 -Mode NonAuthoritative -Target DC02 -WhatIf
.\Invoke-LabSysvolResync.ps1 -Mode NonAuthoritative -Target DC02
```

| Event on DC02 | Meaning |
|---|---|
| 4114 | SYSVOL replicated folder disabled (`msDFSR-Enabled = FALSE` read) |
| 4614 | Initialised, waiting for initial replication |
| 4604 | Initial sync done — SYSVOL is authoritative again on DC02 |

### Task 3 — Dirty shutdown recovery

```powershell
Invoke-Command DC02 { Set-ItemProperty HKLM:\SYSTEM\CurrentControlSet\Services\DFSR\Parameters -Name StopReplicationOnAutoRecovery -Value 1 -Type DWord }
# host: power off DC02 hard (Stop-VM DC02 -TurnOff), then start it
Get-WinEvent -ComputerName DC02 -LogName 'DFS Replication' -MaxEvents 10 | Where-Object Id -in 2212, 2213, 2214
```

Event **2213** gives the volume GUID and the resume command. On Windows Server 2025 use CIM instead of `wmic`:

```powershell
Invoke-Command DC02 {
  Get-CimInstance -Namespace root\microsoftdfs -ClassName DfsrVolumeConfig |
    Where-Object VolumeGuid -eq '<GUID from event 2213>' | Invoke-CimMethod -MethodName ResumeReplication
}
```

Expect 2212 (recovering) and 2214 (recovered). If your build recovers automatically (2212/2214 without 2213), record
that and check the `StopReplicationOnAutoRecovery` value.

### Task 4 — Secure channel after a checkpoint restore

1. Force a password change so the checkpoint becomes stale: on CL01 `Reset-ComputerMachinePassword`.
2. Revert CL01 to checkpoint `old`. Try to log on with a domain account: *"The trust relationship between this workstation and the primary domain failed."*
3. Log on with the local administrator and diagnose:

```powershell
Test-ComputerSecureChannel -Verbose
nltest /sc_query:corp.example.com
Get-WinEvent -ComputerName DC01 -FilterHashtable @{ LogName = 'System'; Id = 5722 } -MaxEvents 3
```

4. Repair without rejoin and confirm:

```powershell
Test-ComputerSecureChannel -Repair -Credential (Get-Credential CORP\adm.alex)
Test-ComputerSecureChannel
(Get-ADComputer CL01).SID           # on DC01 - unchanged
```

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| GPO | `Get-GPRegistryValue` | ScreenSaveTimeOut = 600 |
| SYSVOL resync | DFS Replication log on DC02 | 4114 → 4614 → 4604 |
| Dirty shutdown | Same log | 2213 → (resume) → 2212 → 2214 |
| SYSVOL consistent | `Get-ChildItem \\DC02\SYSVOL\corp.example.com\Policies` vs DC01 | Same GPO folders |
| Secure channel | `Test-ComputerSecureChannel` | True; SID unchanged |

## 10. Expected Output

```text
PS> Get-WinEvent -ComputerName DC02 -LogName 'DFS Replication' -MaxEvents 3 | Select Id, Message
  Id Message
  -- -------
4604 The DFS Replication service successfully initialized the SYSVOL replicated folder at local path
     C:\Windows\SYSVOL\domain. This member has completed initial synchronization of SYSVOL with partner DC01...
4614 The DFS Replication service initialized SYSVOL at local path C:\Windows\SYSVOL\domain and is waiting to
     perform initial replication...
4114 The replicated folder at local path C:\Windows\SYSVOL\domain has been disabled...

PS> Test-ComputerSecureChannel -Verbose
VERBOSE: Performing the operation "Test-ComputerSecureChannel" on target "CL01".
VERBOSE: The secure channel between the local computer and the domain corp.example.com is broken.
False
```

## 11. Troubleshooting Scenarios

| Symptom | Cause | Fix |
|---|---|---|
| No 4114 on DC02 | AD change not yet replicated or not polled | `repadmin /syncall /AdeP`; `dfsrdiag pollad` on DC02 |
| 4614 but never 4604 | DC02 cannot replicate from a partner (firewall, partner unhealthy) | Fix the partner first; `dfsrdiag replicationstate` |
| SYSVOL bad on **all** DCs | Non-authoritative restore would copy bad data | Authoritative mode on the best DC (`-Mode Authoritative`) after restoring files there — lab 05-05-05 |
| `Test-ComputerSecureChannel -Repair` fails | Account deleted in AD or no DC reachable | Recreate/restore the account (Recycle Bin) or fix DNS; rejoin only as last resort |
| Restored GPO not applied | Links missing | Re-create links |

## 12. Final Solution

The GPO is restored from backup; DC02's SYSVOL was resynchronised non-authoritatively; DFSR on DC02 resumed after the
dirty shutdown; CL01's secure channel is repaired with its original SID and group memberships.

## 13. Lessons Learned

- GPOs live in two places (AD and SYSVOL); GPO backups cover both, but not links.
- Non-authoritative SYSVOL resync fixes one bad DC; authoritative is for "bad everywhere".
- Read DFSR events in sequence — they are the progress bar.
- Repair secure channels; rejoining is the expensive option.

## 14. Cleanup and Reset

```powershell
Remove-GPO -Name 'Lab - Desktop Settings'
Remove-Item C:\GPOBackup -Recurse -Force
Invoke-Command DC02 { Remove-ItemProperty HKLM:\SYSTEM\CurrentControlSet\Services\DFSR\Parameters -Name StopReplicationOnAutoRecovery -ErrorAction SilentlyContinue }
```

Delete CL01's `old` checkpoint, or revert all VMs to their pre-lab checkpoints.
