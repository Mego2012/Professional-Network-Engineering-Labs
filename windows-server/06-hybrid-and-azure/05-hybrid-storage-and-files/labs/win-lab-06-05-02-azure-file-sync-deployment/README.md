# Lab 06-05-02 — Azure File Sync Deployment: Storage Sync Service, Server Registration, Sync Group, Cloud Tiering, Monitoring and a DFS-R Replacement Plan

| Item | Value |
|---|---|
| Lab ID | `win-lab-06-05-02-azure-file-sync-deployment` |
| Track / Module | Windows Server — [06-05 Hybrid Storage and Files](../../README.md) |
| Level | 1 Fundamentals (lab.yaml `level: fundamentals`) |
| Difficulty | Beginner |
| Estimated time | 120 minutes |
| Platforms | Hyper-V, VirtualBox or VMware Workstation (2 VMs) + your own Azure subscription |
| Requirements | Azure subscription; Azure File Sync agent; Az PowerShell with Az.StorageSync; Windows Server 2025 evaluation x2 — section 3 |
| Exam mapping | AZ-802 5.1.c, 5.1.d, 5.1.e (planning) — confirm on learn.microsoft.com |
| Scope | Modern — Windows Server 2025 + Azure File Sync |
| Validation status | Static review — not executed against a live subscription; outputs are representative |

> **Cost.** Storage account (Standard_LRS) + a few hundred MiB + sync transactions; the Storage Sync Service bills per
> registered server beyond the one included per service (check the current pricing page). Resources are tagged
> `lab=win-lab-06-05-02`; section 14 deletes the resource group after unregistering the server.

## 1. Objective

- Explain the Azure File Sync objects (Storage Sync Service, registered server, sync group, cloud endpoint, server endpoint) and their cardinality rules.
- Install the agent, register SRV-FS01 and create a sync group whose server endpoint has cloud tiering with a volume free-space policy.
- Tier a file on demand, observe the *Offline* attribute and recall it.
- Monitor sync with the portal, Azure Monitor metrics, telemetry events 9102/9121 and a metric alert on *Server online status*.
- Write a DFS-R → Azure File Sync replacement plan that keeps the DFS namespace (executed in lab 06-05-04).

## 2. Scenario

The Projects share on SRV-FS01 grows by 10 GB a year and the branch servers already replicate it with DFS-R. Before
the migration project starts, the architect wants one server synchronised with an Azure file share, cloud tiering
proven, and monitoring that pages someone when the server stops syncing.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | DC, DNS `corp.example.com` | Windows Server 2025 evaluation | 2 / 4 GB | 1 |
| SRV-FS01 | File server, agent, server endpoint `D:\Projects` | Windows Server 2025 evaluation + 20 GB VHDX (NTFS) | 2 / 4 GB | 1 |
| LAB-SW | External switch with NAT | Hypervisor | — | 1 |
| AZURE | `rg-lab-06-05-02`: storage account `stlabsync<suffix>`, share `projects`, `sss-lab-06-05-02` | Azure | — | 1 |

**Requirements (lab.yaml `requirements`):**

- Azure subscription you own; cost drivers listed above.
- Azure File Sync agent for Windows Server 2025 (free, Microsoft Download Center) — agent versions expire, use a current one.
- Az PowerShell 12.x+ including `Az.StorageSync`; two Windows Server 2025 evaluation VMs.
- Hypervisor: Hyper-V, VirtualBox or VMware Workstation. Only outbound HTTPS 443 is needed — TCP 445 stays closed.

## 4. Topology

```mermaid
flowchart LR
    DC["DC01 10.0.100.10<br/>corp.example.com"] --- SW["LAB-SW 10.0.100.0/24"]
    FS["SRV-FS01 10.0.100.40<br/>agent FileSyncSvc<br/>D:\\Projects (NTFS)"] --- SW
    SW -- "NAT · HTTPS 443 only" --> SSS
    subgraph AZ["rg-lab-06-05-02"]
      SSS["Storage Sync Service<br/>sss-lab-06-05-02"] --> SG["Sync group projects"]
      SG --> CE["Cloud endpoint<br/>stlabsync&lt;suffix&gt;/projects"]
      SG --> SE["Server endpoint<br/>SRV-FS01 D:\\Projects<br/>tiering 20 % free / 30 days"]
    end
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 (forwarder to the NAT resolver) |
| SRV-FS01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 | 10.0.100.10 |

## 6. VLAN Table

Not applicable — single untagged segment; Azure File Sync uses outbound HTTPS only.

## 7. Configuration Files

| File | Run on | Purpose |
|---|---|---|
| [scripts/Deploy-LabFileSync.ps1](scripts/Deploy-LabFileSync.ps1) | SRV-FS01 (agent installed, `Connect-AzAccount` done) | Resource group, storage account, share, Storage Sync Service, sync group, cloud endpoint, server registration, server endpoint with tiering; `-WhatIf` supported |

## 8. Implementation Steps

### Task 1 — Prepare SRV-FS01

```powershell
Initialize-Disk 1 -PartitionStyle GPT; New-Partition 1 -UseMaximumSize -DriveLetter D | Format-Volume -FileSystem NTFS -NewFileSystemLabel Data
New-Item D:\Projects\Alpha, D:\Projects\Archive -ItemType Directory | Out-Null
1..200 | ForEach-Object { fsutil file createnew "D:\Projects\Archive\drawing-$_.bin" 2097152 | Out-Null }   # 400 MB of cold data
'kick-off notes' | Set-Content D:\Projects\Alpha\notes.txt
```

Install the agent (`StorageSyncAgent_WS2025.msi`), accept Microsoft Update for agent updates, and finish without
registering (you will register from PowerShell).

### Task 2 — Deploy with the script

```powershell
Connect-AzAccount
.\Deploy-LabFileSync.ps1 -Suffix 7310 -WhatIf
.\Deploy-LabFileSync.ps1 -Suffix 7310
```

Read the script while it runs; each block maps to one object in the topology. Rules to remember:

| Object | Rule |
|---|---|
| Registered server | A server registers with **one** Storage Sync Service only |
| Sync group | Exactly **one** cloud endpoint, one or more server endpoints |
| Server endpoint | NTFS, not ReFS, not a mapped drive, no overlap with another endpoint; tiering not on the system volume |

### Task 3 — Watch the initial upload

```powershell
Get-WinEvent -LogName Microsoft-FileSync-Agent/Telemetry -MaxEvents 20 |
    Where-Object Id -in 9102, 9302 | Format-Table TimeCreated, Id, Message -Wrap
```

Event **9102** closes each sync session; check `SyncDirection` (Upload), `HResult 0` and `PerItemErrorCount 0`. In the
portal open *sss-lab-06-05-02 > Sync groups > projects*: the server endpoint shows *Healthy* when upload ends.

### Task 4 — Cloud tiering by hand

```powershell
Import-Module 'C:\Program Files\Azure\StorageSyncAgent\StorageSync.Management.ServerCmdlets.dll'
Invoke-StorageSyncCloudTiering -Path D:\Projects\Archive\drawing-1.bin
attrib D:\Projects\Archive\drawing-1.bin                 # shows the O (offline) attribute
(Get-Item D:\Projects\Archive\drawing-1.bin).Attributes  # ... Offline, ReparsePoint
Invoke-StorageSyncFileRecall -Path D:\Projects\Archive\drawing-1.bin
Get-StorageSyncHeatStoreInformation -VolumePath D:\ -ReportDirectoryPath D:\Projects -Limit 5
```

Policy logic: the **volume free-space** policy (20 %) is evaluated first and wins over the **date** policy (30 days); on
a mostly empty 20 GB disk nothing tiers automatically, which is why you tiered by hand.

### Task 5 — Monitoring and an alert

1. Portal → *Storage Sync Service > Metrics*: add *Server online status*, *Sync session result*, *Files not syncing*.
2. Create an action group (e-mail to you) and a metric alert:

```powershell
$sss = Get-AzStorageSyncService -ResourceGroupName rg-lab-06-05-02 -Name sss-lab-06-05-02
$ag = New-AzActionGroup -ResourceGroupName rg-lab-06-05-02 -Name ag-lab-files -ShortName labfiles -Location Global `
      -Receiver (New-AzActionGroupEmailReceiverObject -Name admin -EmailAddress 'admin@example.com')
$cond = New-AzMetricAlertRuleV2Criteria -MetricName ServerHeartbeat -TimeAggregation Maximum -Operator LessThan -Threshold 1
Add-AzMetricAlertRuleV2 -ResourceGroupName rg-lab-06-05-02 -Name 'afs-server-offline' -TargetResourceId $sss.ResourceId `
      -Condition $cond -WindowSize 01:00:00 -Frequency 00:15:00 -Severity 2 -ActionGroupId $ag.Id
```

Replace `admin@example.com` with an address you read. The metric's display name is *Server online status*; its
API name is shown in the portal metric picker — confirm it there if the cmdlet rejects `ServerHeartbeat`.

### Task 6 — DFS-R replacement plan (paper + read-only inventory)

If you still have the DFS lab from module 04-02, inventory it; otherwise use the table as a template:

```powershell
Get-DfsReplicationGroup | Get-DfsReplicatedFolder | Select-Object GroupName, FolderName, DfsnPath
Get-DfsrMembership | Select-Object GroupName, ComputerName, ContentPath, ReadOnly, Enabled
```

| Step | Your plan for each replicated folder |
|---|---|
| Hub member that uploads first (full data set, no tiering) | |
| Members whose DFS-R membership is disabled, and when | |
| Namespace targets that stay unchanged | |
| When the replication group is removed | |

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Server registered | `Get-AzStorageSyncServer -ParentObject $sss` | SRV-FS01, agent version, `LastHeartBeat` recent |
| Endpoint | `Get-AzStorageSyncServerEndpoint -ParentObject $sg` | `D:\Projects`, CloudTiering On, 20 % |
| Upload done | event 9102 | `HResult 0`, `PerItemErrorCount 0` |
| Data in Azure | Portal *Storage browser > File shares > projects* | `Alpha`, `Archive` |
| Tiering | `attrib` on the tiered file | `O` attribute, size on disk 0 |
| Connectivity | `Test-StorageSyncNetworkConnectivity` | All endpoints *Succeeded* |
| Alert | `Get-AzMetricAlertRuleV2 -ResourceGroupName rg-lab-06-05-02` | `afs-server-offline` enabled |

## 10. Expected Output

Representative event 9102 text (fields abbreviated):

```text
Sync session completed.
SyncGroupName: projects  ReplicaName: SRV-FS01-projects  SyncDirection: Upload
HResult: 0  SyncFileCount: 202  SyncDirectoryCount: 2  PerItemErrorCount: 0  TransferredFiles: 202
```

```text
PS> attrib D:\Projects\Archive\drawing-1.bin
A          O   D:\Projects\Archive\drawing-1.bin
```

## 11. Troubleshooting Scenarios

| # | How to break it | Symptom | Diagnose | Root cause | Fix |
|---|---|---|---|---|---|
| 1 | `Stop-Service FileSyncSvc; Set-Service FileSyncSvc -StartupType Disabled` | Portal: server *Appears offline*; alert fires after up to an hour | `Get-Service FileSyncSvc`; metric *Server online status* = 0 | Agent not running | Set startup Automatic, start the service |
| 2 | Try to add a second server endpoint at `D:\Projects\Alpha` | Creation fails | Error text about overlapping endpoints | Server endpoints cannot overlap | Use one endpoint per root path |
| 3 | On SRV-FS01 create a file whose name ends in a dot: `New-Item -ItemType File -Path '\\?\D:\Projects\Alpha\draft.'` | Files not syncing > 0 | Event 9121; `Debug-StorageSyncServer -FileSyncErrorsReport` | Unsupported name/path | Rename the item; re-check the report |

## 12. Final Solution

SRV-FS01 is registered to `sss-lab-06-05-02`; sync group `projects` has the cloud endpoint `stlabsync<suffix>/projects`
and the server endpoint `D:\Projects` with cloud tiering (20 % volume free space, 30 days). The initial upload finished
without per-item errors, a tiered file was recalled, and the `afs-server-offline` alert notifies the action group.
The DFS-R plan names the hub member for the initial upload, disables the other memberships before their endpoints are
created and keeps the DFS namespace untouched.

## 13. Lessons Learned

- Azure File Sync needs only outbound 443, which is why it is the usual answer when TCP 445 to Azure is blocked.
- The free-space policy has priority; on a large, empty volume the date policy does nothing until space runs low.
- 9102 is the first event to read; 9121 lists items that did not sync.
- Monitoring belongs in the deployment, not after the first outage: alert on heartbeat and files not syncing.
- DFS Namespaces stay; only DFS Replication is replaced.

## 14. Cleanup and Reset

```powershell
$sss = Get-AzStorageSyncService -ResourceGroupName rg-lab-06-05-02 -Name sss-lab-06-05-02
$sg  = Get-AzStorageSyncGroup -ParentObject $sss -Name projects
Invoke-StorageSyncFileRecall -Path D:\Projects                     # bring tiered files back before removal
Get-AzStorageSyncServerEndpoint -ParentObject $sg | Remove-AzStorageSyncServerEndpoint -Force
Get-AzStorageSyncServer -ParentObject $sss | Unregister-AzStorageSyncServer -Force
Remove-AzResourceGroup -Name rg-lab-06-05-02 -Force
```

Uninstall the agent from SRV-FS01 (*Apps > Storage Sync Agent*) or revert both VMs to the pre-lab checkpoint.
Recall before removing the endpoint: tiered files left behind are unusable stubs.
