# Lab 02-04-03 — Replication Failure Recovery: DNS CNAME Loss, Disabled Inbound Replication, Lingering Objects and USN Rollback

**Scope:** Modern — Windows Server 2022/2025; maps to AZ-802. Legacy MCSA mapping: 70-742.

| Item | Value |
|---|---|
| Lab ID | `win-lab-02-04-03-replication-failure-recovery` |
| Track / Module | Windows Server — [02-04 FSMO and Replication](../../README.md) |
| Level | 3 Advanced |
| Difficulty | Advanced |
| Estimated time | 210 minutes (plus a 3-day isolation period for Task 4, or a prepared checkpoint) |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2025/2022 evaluation (180 days), two-site topology from Lab 02-04, Hyper-V recommended for Task 5; not CML-Free compatible |
| Exam mapping | AZ-802 — troubleshoot AD replication, on-premises AD and name resolution; configure replication; legacy 70-742 |
| Validation status | Static review — not executed on an emulator or hypervisor |

## 1. Objective

- Triage forest replication with `repadmin /replsummary`, `/showrepl * /csv`, `dcdiag` and the Directory Service log, and map error codes to layers.
- Repair a **DNS lookup failure (8524)** caused by a missing `<DSA GUID>._msdcs` CNAME.
- Find and clear **disabled inbound replication** left over from maintenance (8457).
- Understand the **tombstone lifetime**, detect a DC that has been offline too long (2042/8614) and remove **lingering objects** with `repadmin /removelingeringobjects` in **advisory mode** first.
- Recognise **USN rollback** (2095), see how **VM-GenerationID** protection behaves after a checkpoint revert, and know the only safe fix for real rollback.
- Verify **strict replication consistency**.

## 2. Scenario

Following a weekend of WAN works and a hypervisor maintenance window, BR1 users see stale group memberships,
a user deleted on Friday can still log on at the branch, and the monitoring system shows replication errors from
BR1-DC01. A junior admin also "fixed" a problem on DC02 by reverting it to a checkpoint. Recover replication
without losing data and without introducing new inconsistencies.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01, DC02 | HQ DCs | Windows Server 2025 (from Lab 02-01) | 2 / 2–4 GB | 2 |
| BR1-DC01 | Branch DC, fault target | Windows Server 2025 Server Core (from Lab 02-04) | 2 / 2 GB | 1 |
| RTR01 | Router, isolation point | Windows Server 2025 Server Core | 1 / 1 GB | 1 |
| LAB-SW, BR1-SW | Segments | Hyper-V private switches | — | 2 |

Evaluation media is sufficient. Task 4 needs either a 3-day wait or a pair of checkpoints prepared in advance by the
instructor (take them after the isolation period on a practice run). Task 5 behaviour depends on the hypervisor
exposing VM-GenerationID (Hyper-V does; check your platform's documentation for others). **Not CML-Free compatible.**

## 4. Topology

```mermaid
flowchart LR
    subgraph HQ["Site HQ — LAB-SW 10.0.100.0/24"]
        DC01["DC01 10.0.100.10<br/>Ethernet"]
        DC02["DC02 10.0.100.11<br/>Ethernet (Fault D: checkpoint revert)"]
    end
    subgraph BR1["Site BR1 — BR1-SW 10.1.100.0/24"]
        B1["BR1-DC01 10.1.100.10<br/>Ethernet (Faults A, B, C)"]
    end
    RTR01["RTR01<br/>HQ 10.0.100.1 | BR1 10.1.100.1"]
    DC01 -- "LAB-SW port1" --- RTR01
    DC02 -- "LAB-SW port2" --- RTR01
    RTR01 -- "BR1-SW port1 (disabled during Fault C)" --- B1
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS client | AD site |
|---|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 10.0.100.11, 127.0.0.1 | HQ |
| DC02 | Ethernet | 10.0.100.11/24 | 10.0.100.1 | 10.0.100.10, 127.0.0.1 | HQ |
| BR1-DC01 | Ethernet | 10.1.100.10/24 | 10.1.100.1 | 10.0.100.10, 127.0.0.1 | BR1 |
| RTR01 | HQ / BR1 | 10.0.100.1/24 / 10.1.100.1/24 | — | — | — |

## 6. VLAN Table

No 802.1Q VLANs — `LAB-SW` (HQ) and `BR1-SW` (BR1) are separate private virtual switches joined by RTR01.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/Invoke-LabReplicationFault.ps1](scripts/Invoke-LabReplicationFault.ps1) | DC01 (instructor) | Faults A (CNAME), B (inbound disabled), C (TSL 2 days, isolation, deletions); `-WhatIf` |
| [scripts/Get-LabReplicationReport.ps1](scripts/Get-LabReplicationReport.ps1) | DC01 | Read-only triage: links with error hints, DSA options, key Directory Service events |

## 8. Implementation Steps

**Task 0 — Prepare (instructor)**

```powershell
repadmin /regkey * +strict                         # strict replication consistency on every DC (verify, then keep)
.\Invoke-LabReplicationFault.ps1 -Fault C -WhatIf
.\Invoke-LabReplicationFault.ps1 -Fault C          # start of the 3-day isolation
# ...3 days later (or restore the prepared checkpoints of all three DCs):
Invoke-Command rtr01.corp.example.com { Enable-NetAdapter -Name BR1 }
.\Invoke-LabReplicationFault.ps1 -Fault A
.\Invoke-LabReplicationFault.ps1 -Fault B
```

Fault D is done in Task 5.

**Task 1 — Triage**

```powershell
repadmin /replsummary
.\Get-LabReplicationReport.ps1 | Format-Table -AutoSize -Wrap
dcdiag /s:BR1-DC01 /test:Replications /test:Connectivity /v
```

Order the faults by layer: name resolution (8524) → configuration (DSA options, 8457) → data consistency (2042,
8614, 1988). Fix them in that order — later tests are meaningless while DNS is broken.

**Task 2 — Fault A: DNS lookup failure (8524)**

```powershell
$guid = (Get-ADObject (Get-ADDomainController BR1-DC01).NTDSSettingsObjectDN -Properties objectGUID).objectGUID
Resolve-DnsName "$guid._msdcs.corp.example.com"                      # NXDOMAIN
Invoke-Command br1-dc01.corp.example.com { Get-Service Netlogon }   # Stopped
```

Replication finds partners by `<DSA GUID>._msdcs.<forest root>` (a CNAME to the DC's FQDN). Netlogon registers it.

```powershell
Invoke-Command br1-dc01.corp.example.com { Start-Service Netlogon; nltest /dsregdns }
repadmin /replicate DC01 BR1-DC01 'DC=corp,DC=example,DC=com'
```

**Task 3 — Fault B: inbound replication disabled (8457)**

```powershell
repadmin /options BR1-DC01                  # Current DSA Options: IS_GC DISABLE_INBOUND_REPL
repadmin /options BR1-DC01 -DISABLE_INBOUND_REPL
repadmin /syncall BR1-DC01 /AeP             # pull from all partners now
```

Disabling inbound/outbound replication is legitimate during maintenance (e.g. before a risky schema extension
test) — it must be part of the change's back-out plan.

**Task 4 — Fault C: tombstone lifetime exceeded and lingering objects**

After reconnecting, BR1-DC01 logs **2042** (*It has been too long since this machine last replicated*) and HQ DCs
refuse to replicate from it (8614). The five `linger*` users still exist on BR1-DC01 but were deleted and
garbage-collected on DC01 — they are **lingering objects**. With strict consistency on, they cannot be
reintroduced to HQ; they must be removed:

```powershell
$dc01Guid = (Get-ADObject (Get-ADDomainController DC01).NTDSSettingsObjectDN -Properties objectGUID).objectGUID
# 1. Advisory mode: list what WOULD be removed (logged as event 1946 on BR1-DC01)
repadmin /removelingeringobjects BR1-DC01 $dc01Guid 'DC=corp,DC=example,DC=com' /advisory_mode
# 2. Review, then remove for real for every writable NC the DCs share
repadmin /removelingeringobjects BR1-DC01 $dc01Guid 'DC=corp,DC=example,DC=com'
repadmin /removelingeringobjects BR1-DC01 $dc01Guid 'CN=Configuration,DC=corp,DC=example,DC=com'
repadmin /removelingeringobjects BR1-DC01 $dc01Guid 'DC=DomainDnsZones,DC=corp,DC=example,DC=com'
repadmin /removelingeringobjects BR1-DC01 $dc01Guid 'DC=ForestDnsZones,DC=corp,DC=example,DC=com'
```

The source (DC01) is the **reference DC** whose view is trusted; also check the reverse direction (objects on DC01
that are lingering relative to BR1-DC01) before re-enabling replication. Only after cleanup is complete may the
quarantine be lifted on BR1-DC01 for one replication cycle:

```powershell
Invoke-Command br1-dc01.corp.example.com {
    Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\NTDS\Parameters' -Name 'Allow Replication With Divergent and Corrupt Partner' -Value 1 -Type DWord }
repadmin /syncall BR1-DC01 /AeP
Invoke-Command br1-dc01.corp.example.com {
    Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\NTDS\Parameters' -Name 'Allow Replication With Divergent and Corrupt Partner' -Value 0 -Type DWord }
```

In production, a DC offline longer than the tombstone lifetime is normally **demoted (forced) and rebuilt**
([Lab 02-01-03](../../../01-adds-deployment/labs/win-lab-02-01-03-dc-failure-metadata-cleanup/README.md)) rather than repaired.

**Task 5 — Fault D: checkpoint revert of DC02 (USN rollback protection)**

```powershell
# Hyper-V host: DC02 must have a checkpoint older than recent changes
Checkpoint-VM -Name DC02 -SnapshotName before-change
# DC01: make changes that replicate to DC02
1..3 | ForEach-Object { New-ADUser -Name "rollback$_" }
repadmin /syncall DC01 /AdeP
# Host: revert DC02 (the "junior admin")
Restore-VMSnapshot -VMName DC02 -Name before-change -Confirm:$false; Start-VM DC02
```

On Windows Server 2012+ DCs running on a hypervisor that exposes **VM-GenerationID**, the DC detects the revert,
resets its **InvocationID**, discards its RID pool and re-replicates — expect a Directory Service event reporting
the generation ID change (2170 on current builds) and `repadmin /showrepl DC02` returning to success; the
rollback users reappear on DC02 by replication. Without that protection the DC would log **2095**, pause Netlogon
and set *Dsa Not Writable* — a real USN rollback whose only supported fix is to **force-demote and rebuild** the DC
(never restore it with a snapshot). Compare `Get-ADDomainController DC02 | Select InvocationId` before and after.

**Task 6 — Final health**

```powershell
repadmin /replsummary
repadmin /showrepl * /csv | ConvertFrom-Csv | Where-Object 'Number of Failures' -ne 0
dcdiag /e /q
```

## 9. Verification

| Command | What it proves |
|---|---|
| `repadmin /replsummary` | 0 fails on every source/destination |
| `Resolve-DnsName <BR1-DC01 DSA GUID>._msdcs.corp.example.com` | CNAME restored |
| `repadmin /options BR1-DC01` | Only `IS_GC` |
| `Get-ADUser -Filter "Name -like 'linger*'" -Server BR1-DC01` | No result: lingering objects removed |
| `repadmin /regkey * ` (shows *Strict Replication Consistency*) | Strict mode = 1 on every DC |
| `.\Get-LabReplicationReport.ps1 \| ? Section -eq Events` | No new 2042/1988/2095 after the fixes |
| `Get-ADObject 'CN=Directory Service,CN=Windows NT,CN=Services,CN=Configuration,DC=corp,DC=example,DC=com' -Properties tombstoneLifetime` | Restored to 180 (section 14) |

## 10. Expected Output

Representative triage output:

```text
PS C:\Lab> .\Get-LabReplicationReport.ps1 | Format-Table Section, Destination, Source, NC, Failures, LastError, Hint -AutoSize

Section Destination Source   NC                               Failures LastError Hint
------- ----------- ------   --                               -------- --------- ----
Link    DC01        BR1-DC01 DC=corp,DC=example,DC=com        12       8524      DNS lookup failure: check <DSA GUID>._msdcs CNAME and A record
Link    BR1-DC01    DC01     DC=corp,DC=example,DC=com        7        8457      Destination DC has inbound replication disabled
Options BR1-DC01                                                                 IS_GC,DISABLE_INBOUND_REPL
Events  BR1-DC01                                                                 2042x1 1925x3
```

```text
C:\> repadmin /removelingeringobjects BR1-DC01 <DC01 DSA GUID> DC=corp,DC=example,DC=com /advisory_mode
RemoveLingeringObjects successfully called with advisory mode for the naming context on BR1-DC01.
Check the event logs on BR1-DC01 for the result of the advisory mode.
```

(Event 1946 per object found, 1942 as the summary.)

## 11. Troubleshooting Scenarios

The four faults above are the main exercise. Two common mistakes during recovery:

**Fault E — Lingering object cleanup run against the wrong reference**

- *Break it:* run step 2 with BR1-DC01 as the reference for DC01 (`repadmin /removelingeringobjects DC01 <BR1-DC01 GUID> …`).
- *Symptoms:* advisory mode on DC01 reports objects created at HQ during the isolation as "lingering".
- *Diagnose:* always read the advisory output and compare object creation times (`repadmin /showobjmeta`).
- *Root cause:* the command removes objects on the target that do not exist on the reference — a stale reference deletes good data.
- *Fix:* choose an authoritative, healthy reference DC (the one that replicated continuously); never skip advisory mode.

**Fault F — Divergence registry value left at 1**

- *Break it:* forget to reset *Allow Replication With Divergent and Corrupt Partner* after Task 4.
- *Symptoms:* none immediately — the next long isolation silently reintroduces lingering objects.
- *Diagnose:* `Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\NTDS\Parameters'` on every DC; include it in `Get-LabReplicationReport` checks.
- *Root cause:* the value disables the quarantine that protects against divergent partners.
- *Fix:* set it to 0 (or delete it) immediately after the one controlled replication.

## 12. Final Solution

All partners replicate without errors: BR1-DC01's `_msdcs` CNAME is re-registered by Netlogon, inbound replication
is enabled, lingering objects were removed from BR1-DC01 against reference DC01 (advisory mode first) and the
divergence override is back to 0; DC02 recovered from the checkpoint revert through VM-GenerationID protection with
a new InvocationID; strict replication consistency is on everywhere and the tombstone lifetime is restored to 180
days. Scripts: [Invoke-LabReplicationFault.ps1](scripts/Invoke-LabReplicationFault.ps1) ·
[Get-LabReplicationReport.ps1](scripts/Get-LabReplicationReport.ps1).

## 13. Lessons Learned

- Fix replication bottom-up: DNS (8524) and connectivity (1722) before data problems.
- Tombstone lifetime is the hard limit for a DC's absence; beyond it, rebuild instead of repairing.
- Lingering-object removal is destructive: advisory mode, a trustworthy reference DC, every naming context.
- Never restore a DC from a VM snapshot as a "fix"; GenerationID protection is a safety net, not a backup strategy.
- Keep strict replication consistency enabled on every DC.

> **ملاحظة:** استخدم دائماً وضع advisory_mode قبل حذف الكائنات العالقة، واختر وحدة تحكم مرجعية سليمة.

### References

- Troubleshooting AD replication errors: <https://learn.microsoft.com/troubleshoot/windows-server/active-directory/diagnose-replication-failures>
- Lingering objects: <https://learn.microsoft.com/troubleshoot/windows-server/active-directory/information-lingering-objects>
- USN rollback and virtualization safeguards: <https://learn.microsoft.com/troubleshoot/windows-server/active-directory/detect-and-recover-from-usn-rollback>

## 14. Cleanup and Reset

```powershell
# DC01 (Enterprise Admin)
Set-ADObject "CN=Directory Service,CN=Windows NT,CN=Services,$((Get-ADRootDSE).configurationNamingContext)" -Replace @{ tombstoneLifetime = 180 }
Get-ADUser -Filter "Name -like 'rollback*'" | Remove-ADUser -Confirm:$false
Remove-ADOrganizationalUnit "OU=LingerTest,DC=corp,DC=example,DC=com" -Recursive -Confirm:$false
Invoke-Command br1-dc01.corp.example.com { Remove-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\NTDS\Parameters' -Name 'Allow Replication With Divergent and Corrupt Partner' -ErrorAction SilentlyContinue }
repadmin /options BR1-DC01 -DISABLE_INBOUND_REPL
```

On the Hyper-V host delete the `before-change` checkpoint of DC02 (`Remove-VMSnapshot -VMName DC02 -Name before-change`)
and any prepared isolation checkpoints. Make sure RTR01's BR1 adapter is enabled. If BR1-DC01 could not be cleaned,
force-demote and rebuild it. In GNS3 delete the project.
