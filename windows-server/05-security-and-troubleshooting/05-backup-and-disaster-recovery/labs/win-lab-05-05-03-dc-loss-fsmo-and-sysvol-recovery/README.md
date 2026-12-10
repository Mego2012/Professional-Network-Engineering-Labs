# Lab 05-05-03 — DC Loss Drill: FSMO Seizure, Metadata Cleanup, SYSVOL Recovery and Secure-Channel Repair

| Item | Value |
|---|---|
| Lab ID | `win-lab-05-05-03-dc-loss-fsmo-and-sysvol-recovery` |
| Track / Module | Windows Server — [05-05 Backup and Disaster Recovery](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Expert |
| Estimated time | 210 minutes |
| Platforms | Hyper-V (recommended: the failure script uses Hyper-V cmdlets and PowerShell Direct), VMware Workstation, GNS3 |
| Requirements | Windows Server 2025/2022 evaluation, Hyper-V host for the simulation script, GPO backups from Lab 05-05-02; not CML-Free compatible |
| Exam mapping | AZ-802 — 1.1.e FSMO roles, 7.3.c recover SYSVOL, 7.3.d replication, 7.3.e on-premises AD, 7.3.g secure channel, 7.2.d Time service |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Run a timed disaster-recovery drill for the **permanent loss of the DC holding all FSMO roles**.
- **Seize** the FSMO roles safely, make the new PDC emulator the time authority and perform **metadata cleanup** of the dead DC (AD, DNS, Sites).
- Detect and recover a damaged **SYSVOL** (GPO inconsistent) with `Restore-GPO` and an **authoritative DFSR SYSVOL sync**, then add a replacement DC with a non-authoritative initial sync.
- Repair a member server whose **secure channel** broke after it was restored from an old checkpoint, and record RTO against the runbook.

## 2. Scenario

09:00, `corp.example.com`: the host running DC01 (schema master, PDC emulator, RID master, all roles) suffers a
storage controller failure; the vendor says the disks are unrecoverable. DC02 still answers logons, but password
changes behave oddly, some GPOs fail on servers, the time on DC02 drifts, and SRV02 — restored from an old checkpoint
during the confusion — refuses domain logons. The DR runbook from Lab 05-05 promises service restoration within
two hours. Start the clock.

## 3. Required Devices

| Device | Role | Suggested image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | Failed DC (all FSMO roles before the drill), never started again | Windows Server 2025/2022 Datacenter | 2 / 4 GB | 1 |
| DC02 | Surviving DC, GC, DNS | Windows Server 2025/2022 Datacenter | 2 / 4 GB | 1 |
| DC03 | Replacement DC built during the drill | Windows Server 2025/2022 Datacenter (fresh install, workgroup) | 2 / 4 GB | 1 |
| SRV02 | Member server / management host with stale machine password | Windows Server 2025/2022 Standard | 2 / 4 GB | 1 |
| LAB-SW | Isolated virtual switch | Hyper-V private virtual switch | — | 1 |

Prerequisites: Labs 05-05 and 05-05-02 (two DCs, GPO backups in `\\DC02\GPOBackup$`, system state backups on DC02 E:).
Instructor preparation for the secure-channel fault: checkpoint SRV02 as `srv02-old`, then run
`Reset-ComputerMachinePassword -Server DC02 -Credential (Get-Credential)` on SRV02 so AD holds a newer machine password
than the checkpoint. Windows Server evaluation (180 days). Five nodes; not CML-Free compatible (no Windows images in CML).

## 4. Topology

```mermaid
flowchart LR
    DC01["DC01 (FAILED)<br/>10.0.100.10/24<br/>former FSMO holder"] -. "Ethernet / port1 (down)" .- SW(("LAB-SW<br/>VLAN 100<br/>10.0.100.0/24"))
    DC02["DC02<br/>10.0.100.11/24<br/>seizes FSMO, PDC time"] -- "Ethernet / port2" --- SW
    DC03["DC03 (new)<br/>10.0.100.12/24<br/>replacement DC"] -- "Ethernet / port3" --- SW
    SRV02["SRV02<br/>10.0.100.21/24<br/>member, stale secure channel"] -- "Ethernet / port4" --- SW
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS (after recovery) | Description |
|---|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 (reserved) | — | Failed; address not reused during the drill |
| DC02 | Ethernet | 10.0.100.11/24 | 10.0.100.1 | 10.0.100.12, 127.0.0.1 | Surviving DC, all FSMO roles |
| DC03 | Ethernet | 10.0.100.12/24 | 10.0.100.1 | 10.0.100.11, 127.0.0.1 | Replacement DC |
| SRV02 | Ethernet | 10.0.100.21/24 | 10.0.100.1 | 10.0.100.11, 10.0.100.12 | Member server |

Change every static DNS client setting that still points to 10.0.100.10 (and DHCP option 006 in real networks).

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Members |
|---|---|---|---|---|
| 100 | SERVERS | 10.0.100.0/24 | 10.0.100.1 (reserved, no router) | DC02, DC03, SRV02 (DC01 disconnected) |

## 7. Configuration Files

| Script | Run on | Purpose |
|---|---|---|
| [scripts/Invoke-LabDcFailureSimulation.ps1](scripts/Invoke-LabDcFailureSimulation.ps1) | Hyper-V host (instructor) | Kill DC01, damage a GPO in DC02 SYSVOL via PowerShell Direct, optionally revert SRV02 (initial state) |
| [scripts/Invoke-LabFsmoSeizure.ps1](scripts/Invoke-LabFsmoSeizure.ps1) | DC02 | Safety check, seize roles, configure PDC time source |
| [scripts/Get-LabDirectoryHealth.ps1](scripts/Get-LabDirectoryHealth.ps1) | DC02 | Read-only health page: DCs, FSMO, stale DNS, replication, dcdiag, SYSVOL/DFSR, GPO consistency, secure channels |

## 8. Implementation Steps

**Task 1 — Pre-drill state and checkpoints (instructor)**

On DC01: `netdom query fsmo` (all roles on DC01), `Backup-GPO -All -Path \\DC02\GPOBackup$`. On the Hyper-V host:
`Checkpoint-VM -Name DC01, DC02, SRV02 -SnapshotName 'pre-05-05-03'`, prepare `srv02-old` as described in section 3,
then:

```powershell
.\Invoke-LabDcFailureSimulation.ps1 -WhatIf
.\Invoke-LabDcFailureSimulation.ps1 -StaleMember
```

**Task 2 — Assess (learner, DC02)** — start a stopwatch (`$drill = [Diagnostics.Stopwatch]::StartNew()`):

```powershell
.\Get-LabDirectoryHealth.ps1 -MemberServer SRV02 | Format-Table -Wrap
netdom query fsmo
w32tm /query /source
```

Decide formally that DC01 will **not** return (seizing is irreversible: DC01 must never be reconnected).

**Task 3 — Seize the roles and fix time (DC02)**

```powershell
.\Invoke-LabFsmoSeizure.ps1 -FailedDc DC01 -TargetDc DC02 -UseLocalClock -WhatIf
.\Invoke-LabFsmoSeizure.ps1 -FailedDc DC01 -TargetDc DC02 -UseLocalClock
w32tm /query /status
```

Use `-NtpServer` with real peers when the lab has Internet access. Check that DC02 is a global catalog
(`Get-ADDomainController DC02 | Select IsGlobalCatalog`).

**Task 4 — Metadata cleanup and DNS (DC02)**

In *Active Directory Users and Computers > Domain Controllers* delete **DC01** and confirm *This domain controller is
permanently offline…* — since Windows Server 2008 this performs metadata cleanup. Alternative with `ntdsutil`:

```powershell
ntdsutil "metadata cleanup" "remove selected server CN=DC01,CN=Servers,CN=Default-First-Site-Name,CN=Sites,CN=Configuration,DC=corp,DC=example,DC=com" quit quit
```

Then in *Active Directory Sites and Services* delete the remaining `DC01` server object if present, and clean DNS:

```powershell
Get-DnsServerResourceRecord -ZoneName _msdcs.corp.example.com -RRType Srv | Where-Object { $_.RecordData.DomainName -like 'dc01.*' } |
    Remove-DnsServerResourceRecord -ZoneName _msdcs.corp.example.com -Force -WhatIf
Get-DnsServerResourceRecord -ZoneName corp.example.com -RRType NS | Where-Object { $_.RecordData.NameServer -like 'dc01.*' } |
    Remove-DnsServerResourceRecord -ZoneName corp.example.com -Force -WhatIf
```

Repeat without `-WhatIf`, also for the `corp.example.com` A/SRV records of DC01 and the `_msdcs` CNAME (DSA GUID) of DC01.
Update DC02's own DNS client list to remove 10.0.100.10.

**Task 5 — SYSVOL and the damaged GPO (DC02)**

```powershell
.\Get-LabDirectoryHealth.ps1 | Where-Object Area -in 'SYSVOL', 'GPO'
Restore-GPO -Name 'SEC-Baseline-MemberServer' -Path \\DC02\GPOBackup$ -WhatIf
Restore-GPO -Name 'SEC-Baseline-MemberServer' -Path \\DC02\GPOBackup$
```

If the whole SYSVOL were damaged on the only surviving DC, you would restore it from the system state backup and mark DC02
**authoritative** for DFSR SYSVOL, as documented in
[Force an authoritative and non-authoritative synchronization for DFSR-replicated SYSVOL](https://learn.microsoft.com/troubleshoot/windows-server/group-policy/force-authoritative-non-authoritative-synchronization):
on DC02 set `msDFSR-Enabled = FALSE` and `msDFSR-options = 1` on
`CN=SYSVOL Subscription,CN=Domain System Volume,CN=DFSR-LocalSettings,CN=DC02,OU=Domain Controllers,DC=corp,DC=example,DC=com`,
restart DFSR (event **4114**), set `msDFSR-Enabled = TRUE`, run `dfsrdiag pollad` (events **4602**/4604). Practise the
sequence now on DC02 so it is a known procedure:

```powershell
$sub = 'CN=SYSVOL Subscription,CN=Domain System Volume,CN=DFSR-LocalSettings,CN=DC02,OU=Domain Controllers,DC=corp,DC=example,DC=com'
Set-ADObject -Identity $sub -Replace @{ 'msDFSR-Enabled' = $false; 'msDFSR-options' = 1 } -WhatIf
```

**Task 6 — Replacement DC (DC03)**

```powershell
Install-WindowsFeature AD-Domain-Services, DNS -IncludeManagementTools
Install-ADDSDomainController -DomainName corp.example.com -InstallDns -ReplicationSourceDC dc02.corp.example.com `
    -Credential (Get-Credential CORP\adm0-alice) -SafeModeAdministratorPassword (Read-Host -AsSecureString -Prompt 'DSRM password') -WhatIf
```

Run it without `-WhatIf`; after the restart, DC03 performs a non-authoritative initial SYSVOL sync from DC02
(DFSR event **4614** then **4604**). Sync its DSRM password from `dsrm-sync` (Lab 05-05-02). Optionally transfer the
RID master to DC03 to spread roles (`Move-ADDirectoryServerOperationMasterRole -Identity DC03 -OperationMasterRole RIDMaster`, a
normal transfer).

**Task 7 — Secure channel (SRV02 console)**

```powershell
Test-ComputerSecureChannel -Verbose
Test-ComputerSecureChannel -Repair -Server DC02 -Credential (Get-Credential CORP\adm0-alice)
nltest /sc_verify:corp.example.com
```

**Task 8 — Verify and record** — `.\Get-LabDirectoryHealth.ps1 -MemberServer SRV02`, `repadmin /replsummary`,
`dcdiag /e /q`; `$drill.Elapsed` → RTO. Update the runbook from Lab 05-05 with the measured time per task and the
decisions that took longest.

## 9. Verification

| Command | Run on | What it proves |
|---|---|---|
| `netdom query fsmo` | DC02 | All five roles on DC02 (or RID on DC03 after transfer) |
| `w32tm /query /source` and `/status` | DC02, DC03 | DC02 reliable source; DC03 syncs from DC02 |
| `Get-ADDomainController -Filter * \| Select Name` | DC02 | Only DC02 and DC03 |
| `.\Get-LabDirectoryHealth.ps1 -MemberServer SRV02` | DC02 | No STALE, UNREACHABLE, INCONSISTENT or BROKEN rows |
| `repadmin /replsummary` | DC02 | 0 failures between DC02 and DC03 |
| `dcdiag /e /q` | DC02 | No errors (no references to DC01) |
| `Get-GPO -Name SEC-Baseline-MemberServer \| Select -Expand Computer` | DC03 | DSVersion = SysvolVersion |
| `nltest /sc_verify:corp.example.com` | SRV02 | `NERR_Success` |

## 10. Expected Output

Representative output (values will differ):

```text
PS C:\Labs> .\Get-LabDirectoryHealth.ps1 -MemberServer SRV02 | Format-Table -Wrap      # before recovery

Area          Item                                        Status       Detail
----          ----                                        ------       ------
DC            DC01.corp.example.com                       UNREACHABLE  Site Default-First-Site-Name, GC True
DC            DC02.corp.example.com                       OK           Site Default-First-Site-Name, GC True
FSMO          PDCEmulator                                 HOLDER DOWN  DC01.corp.example.com
FSMO          RIDMaster                                   HOLDER DOWN  DC01.corp.example.com
DNS           _ldap._tcp.dc._msdcs SRV -> dc01.corp...    STALE        Remove after metadata cleanup
Replication   repadmin /replsummary                       ERRORS       DC01 ... 1722 (The RPC server is unavailable)
SYSVOL        DC02.corp.example.com                       OK           Share=True DfsrState=4 (4 = Normal, ...)
GPO           SEC-Baseline-MemberServer                   INCONSISTENT Computer AD/SYSVOL 12/12; Machine folder present: False
SecureChannel SRV02                                       BROKEN       ... ERROR_ACCESS_DENIED ...
```

```text
PS C:\Labs> netdom query fsmo        # after Task 3
Schema master               DC02.corp.example.com
Domain naming master        DC02.corp.example.com
PDC                         DC02.corp.example.com
RID pool manager            DC02.corp.example.com
Infrastructure master       DC02.corp.example.com
The command completed successfully.
```

## 11. Troubleshooting Scenarios

**Fault A — Seizure refused / "role owner cannot be contacted" loops**

- *Symptoms:* `Move-ADDirectoryServerOperationMasterRole` without `-Force` hangs and fails; with `-Force` the schema/naming roles fail with access denied.
- *Diagnose:* `whoami /groups` (Schema Admins / Enterprise Admins missing); `Get-ADForest | Select SchemaMaster`.
- *Fix:* run as a member of Enterprise Admins + Schema Admins; seize with `-Force` only after confirming DC01 is gone for good.

**Fault B — Clients still try DC01 for minutes per logon**

- *Symptoms:* slow logons, `nltest /dsgetdc:corp.example.com` sometimes returns DC01, `Resolve-DnsName -Type SRV _ldap._tcp.dc._msdcs.corp.example.com` lists dc01.
- *Root cause:* DNS cleanup skipped; Netlogon on the dead DC can no longer remove its own records.
- *Fix:* Task 4 DNS cleanup; remove 10.0.100.10 from all DNS client settings; `ipconfig /flushdns` on clients.

**Fault C — GPO applies partially / gpresult errors on SRV02**

- *Symptoms:* `gpupdate` → *The processing of Group Policy failed… gpt.ini could not be read* or settings missing; health script shows `INCONSISTENT`.
- *Diagnose:* `Get-GPO` versions vs folder content; `Get-ChildItem \\corp.example.com\SYSVOL\corp.example.com\Policies\{<GUID>}`.
- *Fix:* `Restore-GPO` from the latest backup (Task 5); if many GPOs are affected, SYSVOL restore from system state + authoritative DFSR sync.

**Fault D — DC03 promotion succeeds but SYSVOL is not shared**

- *Symptoms:* `net share` on DC03 lacks SYSVOL/NETLOGON; DFSR event **4612**/**2213** or no 4604.
- *Diagnose:* DFS Replication log on DC03; `Get-CimInstance -Namespace root/MicrosoftDfs -ClassName DfsrReplicatedFolderInfo` (State 2 stuck); DC02 health (is DC02's own SYSVOL in state 4?).
- *Fix:* fix DC02 first (authoritative if needed), then `dfsrdiag pollad` on DC03; for event 2213 resume replication with the WMI command printed in the event text.

**Fault E — SRV02 trust relationship failed**

- *Symptoms:* *The trust relationship between this workstation and the primary domain failed*; NETLOGON 3210.
- *Root cause:* checkpoint older than the current machine password in AD.
- *Fix:* `Test-ComputerSecureChannel -Repair` (Task 7) — no rejoin, SID and group memberships preserved.

## 12. Final Solution

DC02 holds the FSMO roles (seized after confirming DC01 is permanently lost) and is the reliable time source; DC01's
metadata, Sites object and DNS records are gone; `SEC-Baseline-MemberServer` is consistent again from the GPO backup; DC03
was promoted from DC02 and shares SYSVOL after a clean initial sync; SRV02's secure channel is repaired. The DR runbook now
records the measured RTO per step. Scripts: [Invoke-LabDcFailureSimulation.ps1](scripts/Invoke-LabDcFailureSimulation.ps1) ·
[Invoke-LabFsmoSeizure.ps1](scripts/Invoke-LabFsmoSeizure.ps1) · [Get-LabDirectoryHealth.ps1](scripts/Get-LabDirectoryHealth.ps1).

## 13. Lessons Learned

- Transfer when possible, seize only when the holder is gone for good — and then never reconnect it.
- Metadata cleanup is AD **and** DNS **and** client DNS settings; the last two are the ones forgotten.
- The new PDC emulator inherits the time-authority duty: configure it immediately or Kerberos follows the drift.
- GPO backups turn a SYSVOL incident into a five-minute restore; the authoritative DFSR procedure is the fallback, practise it.
- Old checkpoints and backups break secure channels; `Test-ComputerSecureChannel -Repair` fixes them without a rejoin.

> **ملاحظة:** لا تُعِد تشغيل وحدة التحكم القديمة (DC01) أبدًا بعد الاستيلاء (Seize) على أدوار FSMO؛ أعد بناءها من جديد.

## 14. Cleanup and Reset

**Option A — revert checkpoints (recommended).** Shut down **all** VMs, delete DC03 (or revert it to its pre-promotion
checkpoint), and restore `pre-05-05-03` on DC01, DC02 and SRV02 together. Never start DC01 while DC02 still runs the
post-seizure state.

**Option B — keep the recovered domain.** Delete the DC01 VM and its disks (`Remove-VM -Name DC01 -Force`), keep DC02/DC03,
remove the instructor checkpoint `srv02-old`, and run `.\Get-LabDirectoryHealth.ps1` once more. Reset the time configuration
to use real NTP peers if the lab gets Internet access.

**Option C — tear down.** Delete all VMs or the GNS3 project (`python3 tools/gns3_lab.py` / `tools/gns3_launcher.py`).
