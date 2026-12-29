# Lab 06-05-04 — DFS-R to Azure File Sync Migration: Hub Upload, Membership Retirement, Namespace Continuity, Alerts and Sync Tickets

| Item | Value |
|---|---|
| Lab ID | `win-lab-06-05-04-dfsr-to-file-sync-migration` |
| Track / Module | Windows Server — [06-05 Hybrid Storage and Files](../../README.md) |
| Level | 2 Intermediate (lab.yaml `level: intermediate`) — staged migration with gates, then four tickets |
| Difficulty | Intermediate |
| Estimated time | 180 minutes |
| Platforms | Hyper-V, VirtualBox or VMware Workstation (4 VMs) + your own Azure subscription |
| Requirements | Azure subscription; Azure File Sync agent; Windows Server 2025 x4 (one as RRAS router) — section 3 |
| Exam mapping | AZ-802 5.1.c, 5.1.d, 5.1.e (confirm on learn.microsoft.com) |
| Scope | Modern — DFS Namespaces + Azure File Sync replacing DFS Replication |
| Validation status | Static review — not executed against a live subscription; outputs are representative |

> **Cost.** Storage account + ~1 GiB + transactions; a second registered server on the same Storage Sync Service may
> be billed. Tag `lab=win-lab-06-05-04`; cleanup unregisters both servers and deletes the resource group.

## 1. Objective

- Gate a migration with measurable checks: zero DFS-R backlog, clean hub upload, branch membership disabled, replication group retired.
- Execute the supported order: hub endpoint first **without** tiering, then disable the branch DFS-R membership, then add the branch endpoint.
- Choose the initial download mode for the branch and enable cloud tiering afterwards.
- Keep the DFS namespace `\\corp.example.com\files\Projects` serving both sites throughout.
- Build metric alerts and solve four sync tickets using portal health, metrics, events 9102/9121 and the error report.

### Success criteria (measurable)

| # | Criterion | Measured with |
|---|---|---|
| S1 | All four gates PASS in order | `Test-LabDfsrMigrationStage.ps1 -Stage ...` output kept in your notes |
| S2 | Both server endpoints *Healthy*, *Files not syncing* = 0 for 1 hour | Portal sync group + metric chart |
| S3 | A file created at the branch appears at HQ via Azure in < 10 minutes | Time-stamped test file |
| S4 | Users still use `\\corp.example.com\files\Projects` with no change | `dfsutil /pktinfo` or `Get-DfsnFolderTarget` |
| S5 | Alert `afs-files-not-syncing` fires during ticket 3 and resolves afterwards | Alert history |

## 2. Scenario

HQ (SRV-FS01) and the branch (SRV-BR01) replicate `Projects` with DFS-R. Conflicts and a 2-day backlog after a WAN
outage convinced management to move to Azure File Sync. Users access the data through the domain namespace and must
not notice the change. The branch has a small disk, so it should cache only hot files.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | DC, DNS, namespace server | Windows Server 2025 evaluation | 2 / 4 GB | 1 |
| SRV-FS01 | HQ hub, first endpoint | Windows Server 2025 + 20 GB VHDX | 2 / 4 GB | 1 |
| SRV-BR01 | Branch member, second endpoint with tiering | Windows Server 2025 + 20 GB VHDX | 2 / 4 GB | 1 |
| R-WAN | LAN router between sites | Windows Server 2025 with RRAS (or any router) | 1 / 2 GB | 1 |
| AZURE | `rg-lab-06-05-04` | Azure | — | 1 |

**Requirements (lab.yaml `requirements`):**

- Azure subscription you own; cost drivers listed above.
- Azure File Sync agent (free) and Az PowerShell 12.x+ (`Az.StorageSync`, `Az.Monitor`).
- Windows Server 2025 evaluation x3 with DFS Namespaces/Replication roles, plus a router VM.
- Starting state: two-member DFS-R folder behind the namespace — reuse [lab 04-02](../../../../04-infrastructure-services/02-dfs-namespaces-and-replication/labs/win-lab-04-02-dfs-namespace-replication/README.md) or build it in task 1.
- Hypervisor: Hyper-V, VirtualBox or VMware Workstation; outbound HTTPS 443.

## 4. Topology

```mermaid
flowchart LR
    subgraph HQ["HQ 10.0.100.0/24"]
      DC["DC01 .10<br/>namespace \\\\corp.example.com\\files"]
      FS["SRV-FS01 .40<br/>D:\\Projects"]
    end
    subgraph BR["Branch 10.1.100.0/24"]
      BR1["SRV-BR01 .40<br/>D:\\Projects (tiering)"]
    end
    HQ --- R["R-WAN<br/>10.0.100.1 / 10.1.100.1"] --- BR
    FS -. "DFS-R (retired in task 6)" .- BR1
    FS -- "HTTPS 443" --> SG["Sync group projects<br/>cloud endpoint stlabdfsr&lt;suffix&gt;/projects"]
    BR1 -- "HTTPS 443 via HQ NAT" --> SG
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 |
| SRV-FS01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 | 10.0.100.10 |
| R-WAN | HQ / BR | 10.0.100.1/24 / 10.1.100.1/24 | NAT host for Internet | — |
| SRV-BR01 | Ethernet | 10.1.100.40/24 | 10.1.100.1 | 10.0.100.10 |

## 6. VLAN Table

| Segment | Subnet | Members |
|---|---|---|
| HQ-SW (untagged) | 10.0.100.0/24 | DC01, SRV-FS01, R-WAN HQ |
| BR-SW (untagged) | 10.1.100.0/24 | SRV-BR01, R-WAN BR |

## 7. Configuration Files

| File | Run on | Purpose |
|---|---|---|
| [scripts/Test-LabDfsrMigrationStage.ps1](scripts/Test-LabDfsrMigrationStage.ps1) | SRV-FS01 (DFS management tools) | Read-only PASS/FAIL gates for each migration stage |

## 8. Implementation Steps

### Task 1 — Starting state (skip if you reuse lab 04-02)

```powershell
# DC01
New-DfsnRoot -Path \\corp.example.com\files -TargetPath \\DC01\files -Type DomainV2
New-DfsReplicationGroup RG-Projects | New-DfsReplicatedFolder -FolderName Projects | Out-Null
Add-DfsrMember -GroupName RG-Projects -ComputerName SRV-FS01, SRV-BR01
Add-DfsrConnection -GroupName RG-Projects -SourceComputerName SRV-FS01 -DestinationComputerName SRV-BR01
Set-DfsrMembership -GroupName RG-Projects -FolderName Projects -ComputerName SRV-FS01 -ContentPath D:\Projects -PrimaryMember $true -Force
Set-DfsrMembership -GroupName RG-Projects -FolderName Projects -ComputerName SRV-BR01 -ContentPath D:\Projects -Force
New-DfsnFolder -Path \\corp.example.com\files\Projects -TargetPath \\SRV-FS01\Projects
New-DfsnFolderTarget -Path \\corp.example.com\files\Projects -TargetPath \\SRV-BR01\Projects
```

Share `D:\Projects` as `Projects` on both servers, seed ~1 GiB of files on SRV-FS01, wait for initial replication.

### Task 2 — Pre-flight gate

```powershell
.\Test-LabDfsrMigrationStage.ps1 -Stage PreFlight
```

Do not continue on FAIL: a backlog means the members hold different data and the "hub has everything" assumption breaks.

### Task 3 — Azure side and hub endpoint (no tiering)

Create `rg-lab-06-05-04`, storage account `stlabdfsr<suffix>`, share `projects` (Transaction optimized), Storage Sync
Service `sss-lab-06-05-04`, sync group `projects` and the cloud endpoint (same commands as lab 06-05-02). Install and
register the agent on SRV-FS01 only, then:

```powershell
New-AzStorageSyncServerEndpoint -ParentObject $sg -Name SRV-FS01-projects -ServerResourceId $hub.ResourceId -ServerLocalPath D:\Projects
```

No `-CloudTiering` yet: the hub must keep the full data set until the migration ends. Wait for the gate:

```powershell
.\Test-LabDfsrMigrationStage.ps1 -Stage HubUploaded
```

### Task 4 — Retire the branch from DFS-R, then add its endpoint

```powershell
Set-DfsrMembership -GroupName RG-Projects -FolderName Projects -ComputerName SRV-BR01 -DisableMembership $true -Force
Update-DfsrConfigurationFromAD -ComputerName SRV-BR01
.\Test-LabDfsrMigrationStage.ps1 -Stage BranchCutover
# on SRV-BR01: install agent, Register-AzStorageSyncServer -ParentObject $sss
New-AzStorageSyncServerEndpoint -ParentObject $sg -Name SRV-BR01-projects -ServerResourceId $br.ResourceId `
   -ServerLocalPath D:\Projects -CloudTiering -VolumeFreeSpacePercent 40 -InitialDownloadPolicy NamespaceThenModifiedFiles
```

The branch already holds the files, so Azure File Sync merges them instead of downloading everything.
`NamespaceThenModifiedFiles` matters for a **new** empty branch: users see the full tree at once and content arrives later.

### Task 5 — Monitoring

```powershell
$cond = New-AzMetricAlertRuleV2Criteria -MetricName ServerSyncSessionResult -TimeAggregation Average -Operator LessThan -Threshold 1
Add-AzMetricAlertRuleV2 -ResourceGroupName rg-lab-06-05-04 -Name afs-sync-failing -TargetResourceId $sss.ResourceId `
  -Condition $cond -WindowSize 01:00:00 -Frequency 00:15:00 -Severity 2 -ActionGroupId $ag.Id
```

Add a second rule `afs-files-not-syncing` on *Files not syncing* `> 0` (average, 30 min). Confirm the metric API names
in the portal's metric picker; the display names are *Sync session result* and *Files not syncing*.

### Task 6 — Retire DFS-R

```powershell
Remove-DfsReplicationGroup -GroupName RG-Projects -RemoveReplicatedFolders -Force
.\Test-LabDfsrMigrationStage.ps1 -Stage Retired
Set-AzStorageSyncServerEndpoint -InputObject (Get-AzStorageSyncServerEndpoint -ParentObject $sg -Name SRV-FS01-projects) -CloudTiering -VolumeFreeSpacePercent 20
Update-AzRmStorageShare -ResourceGroupName rg-lab-06-05-04 -StorageAccountName stlabdfsr<suffix> -Name projects -AccessTier Hot
```

`-RemoveReplicatedFolders` removes the DFS-R definitions, not the files. The namespace targets stay unchanged (S4).

### Task 7 — Tickets

A partner injects one ticket at a time using the commands in the answer key (section 11); you get only the ticket text:

1. *"Branch says new drawings never reach HQ since this morning."*
2. *"HQ users see files called `plan-SRV-BR01.dwg` next to `plan.dwg`."*
3. *"The monitoring alert 'files not syncing' fired overnight."*
4. *"A file uploaded straight into the Azure share by the vendor portal is not visible on either server."*

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Gates | `Test-LabDfsrMigrationStage.ps1` (4 stages) | PASS each |
| Endpoints | `Get-AzStorageSyncServerEndpoint -ParentObject $sg \| Select Name, ServerLocalPath, CloudTiering, SyncStatus` | Two endpoints, tiering on both after task 6 |
| Last sessions | event 9102 on both servers | Upload and download, `HResult 0` |
| Errors | `Debug-StorageSyncServer -FileSyncErrorsReport` | Empty |
| Namespace | `Get-DfsnFolderTarget \\corp.example.com\files\Projects` | Two online targets |
| Alerts | `Get-AzMetricAlertRuleV2 -ResourceGroupName rg-lab-06-05-04` | Two enabled rules |

## 10. Expected Output

```text
PS> .\Test-LabDfsrMigrationStage.ps1 -Stage PreFlight
Gate                          Result Detail
----                          ------ ------
Backlog SRV-FS01 -> SRV-BR01  PASS   0 file(s)
Backlog SRV-BR01 -> SRV-FS01  PASS   0 file(s)
Both memberships enabled      PASS   SRV-FS01=True, SRV-BR01=True

PS> .\Test-LabDfsrMigrationStage.ps1 -Stage Retired
Gate                       Result Detail
----                       ------ ------
Replication group removed  PASS   absent
Namespace targets online   PASS   \\SRV-FS01\Projects, \\SRV-BR01\Projects
```

## 11. Troubleshooting Scenarios

Instructor commands and answers (learners: solve first).

<details><summary>Ticket 1 — branch changes do not reach HQ</summary>

**Inject (SRV-BR01):** `Set-StorageSyncProxyConfiguration -Address 10.1.100.250 -Port 3128` (a proxy that does not exist).
**Evidence:** portal shows SRV-BR01 *Appears offline*; `Test-StorageSyncNetworkConnectivity` fails all endpoints; `Get-StorageSyncProxyConfiguration` shows the proxy.
**Fix:** `Remove-StorageSyncProxyConfiguration`; restart `FileSyncSvc`. **Lesson:** agent proxy settings are separate from WinHTTP/IE settings.

</details>

<details><summary>Ticket 2 — conflict files</summary>

**Inject:** on SRV-BR01 re-enable DFS-R (`Set-DfsrMembership ... -DisableMembership $false`, before task 6) and edit the same file on both servers.
**Evidence:** files named `<name>-<ServerName>[-n].<ext>` (Azure File Sync conflict naming); DFS-R events 4412 on the branch.
**Root cause:** DFS-R and Azure File Sync both replicating the same folder. **Fix:** disable the membership again, keep the newest version, delete conflict copies, finish task 6.

</details>

<details><summary>Ticket 3 — files not syncing</summary>

**Inject (SRV-FS01):** `New-Item -ItemType File -Path '\\?\D:\Projects\Alpha\draft.'` and a file with a path longer than 2,048 characters.
**Evidence:** metric *Files not syncing* > 0, alert fired; event 9121 lists the item and error code; `Debug-StorageSyncServer -FileSyncErrorsReport` names the unsupported trailing dot.
**Fix:** rename/move the items; the metric drops after the next session (S5).

</details>

<details><summary>Ticket 4 — vendor upload not visible</summary>

**Inject:** upload a file through the portal *Storage browser* directly to the `projects` share.
**Evidence:** file exists in Azure, not on servers; no sync session downloads it.
**Root cause:** changes made directly in the Azure share are detected by the change detection job (every 24 h). **Fix:** `Invoke-AzStorageSyncChangeDetection -ParentObject $ce -DirectoryPath Vendor -Recursive` (or `-Path`), then wait for the download session. Long term: vendors upload through a server endpoint.

</details>

## 12. Final Solution

`Projects` is served by Azure File Sync: the cloud endpoint `stlabdfsr<suffix>/projects` (Hot tier), the HQ endpoint
(20 % free-space tiering) and the branch endpoint (40 % free-space tiering). DFS-R group `RG-Projects` is removed, the
namespace still points to both servers, two metric alerts exist, and S1–S5 are met.

## 13. Lessons Learned

- Gate every stage with a measurable check; the backlog check prevents losing the newest data.
- Never let DFS-R and Azure File Sync replicate the same folder — disable the membership before creating the endpoint.
- Hub first, without tiering; tiering comes after the migration.
- DFS Namespaces are the user-facing continuity layer; they are not migrated.
- Direct writes to the Azure share wait for change detection unless you trigger it.

## 14. Cleanup and Reset

```powershell
Invoke-StorageSyncFileRecall -Path D:\Projects                      # on both servers, before removing endpoints
Get-AzStorageSyncServerEndpoint -ParentObject $sg | Remove-AzStorageSyncServerEndpoint -Force
Get-AzStorageSyncServer -ParentObject $sss | Unregister-AzStorageSyncServer -Force
Remove-AzResourceGroup -Name rg-lab-06-05-04 -Force
Remove-DfsnFolder -Path \\corp.example.com\files\Projects -Force     # only if the namespace was created for this lab
```

Uninstall the agent from both servers or revert all VMs to their pre-lab checkpoints.
