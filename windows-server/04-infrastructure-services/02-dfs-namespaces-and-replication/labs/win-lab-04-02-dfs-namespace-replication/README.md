# Lab 04-02 — Domain-Based DFS Namespace with DFS Replication

| Item | Value |
|---|---|
| Lab ID | `win-lab-04-02-dfs-namespace-replication` |
| Track / Module | Windows Server — [04-02 DFS Namespaces and Replication](../../README.md) |
| Level | 1 Fundamentals (lab.yaml `level: fundamentals`) — first domain-based namespace, two targets, two-member DFSR, staging sizing |
| Difficulty | Intermediate |
| Estimated time | 150 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2022/2025 evaluation (180-day, free) x3 (+1 optional for RRAS routing); Windows 11 Enterprise evaluation (90-day, free); any hypervisor — details in section 3 |
| Exam mapping | Modern: AZ-802 manage storage and file services (DFS) — confirm on learn.microsoft.com; Legacy: MCSA 70-740/70-741 "Implement DFS" |
| Scope | Modern — Windows Server 2022/2025 |
| Validation status | Static review — scripts not executed |

## 1. Objective

- Create the domain-based namespace `\\corp.example.com\Files` (Windows Server 2008 mode, ABE) on two namespace servers.
- Publish the folder `Projects` with two targets and a preferred target with client failback.
- Replicate `E:\Projects` between SRV-FS01 and SRV-FS02 with DFSR (full mesh, SRV-FS01 primary) and a correctly sized staging quota.
- Model two AD sites so referral ordering is site-aware.
- Monitor with a health report, backlog and propagation test; fix staging and referral faults.

## 2. Scenario

Corp Example's project data lives on SRV-FS01 at HQ. A branch office (simulated
by AD site `BR1` and subnet `10.0.101.0/24`) needs fast local access to the same
data, users should use one stable path regardless of server, and HQ must keep
working if the branch server fails (and vice versa).

## 3. Required Devices

| Device | Role | Image | Qty |
|---|---|---|---|
| DC01 | DC, DNS, namespace server 1 (site HQ) | Windows Server 2022/2025 | 1 |
| SRV-FS01 | File server, DFSR member (primary), site HQ | Windows Server 2022/2025 + 40 GB data disk (E:) | 1 |
| SRV-FS02 | File server, DFSR member, namespace server 2, site BR1 | Windows Server 2022/2025 + 40 GB data disk (E:) | 1 |
| CL01 | Client in site HQ | Windows 11 | 1 |

**Requirements (lab.yaml `requirements`):**

- Windows Server 2022 or 2025 evaluation (180-day, free from the Microsoft Evaluation Center) or licensed media, 3 VMs
- SRV-FS01 and SRV-FS02 each need a 40 GB data disk (E:)
- R1: a 4th Windows Server evaluation VM with RRAS LAN routing, or Cisco CSR1000v/IOSv (own licensed image or CML reference platform)
- Windows 11 Enterprise evaluation (90-day, free) or Windows 11 Pro/Enterprise licence
- Hypervisor: Hyper-V, VMware Workstation, VirtualBox (free) or GNS3 with self-built Windows QEMU images

## 4. Topology

```mermaid
flowchart LR
    subgraph HQ["AD site HQ — VLAN 100, 10.0.100.0/24"]
        DC01["DC01<br/>10.0.100.10<br/>namespace server"]
        FS1["SRV-FS01<br/>10.0.100.40<br/>\\\\SRV-FS01\\Projects<br/>E:\\Projects (primary)"]
        CL01["CL01<br/>10.0.100.50"]
    end
    subgraph BR1["AD site BR1 — VLAN 101, 10.0.101.0/24"]
        FS2["SRV-FS02<br/>10.0.101.41<br/>\\\\SRV-FS02\\Projects<br/>namespace server"]
    end
    R1["R1 / RRAS router<br/>10.0.100.1 — 10.0.101.1"]
    HQ --- R1 --- BR1
    FS1 <== "DFSR RPC (TCP 135 + dynamic)<br/>RG-Projects / Projects" ==> FS2
    CL01 -. "\\\\corp.example.com\\Files\\Projects" .-> DC01
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | AD site |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | HQ |
| SRV-FS01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 | HQ |
| CL01 | Ethernet | 10.0.100.50/24 | 10.0.100.1 | HQ |
| SRV-FS02 | Ethernet | 10.0.101.41/24 | 10.0.101.1 | BR1 |
| R1 (Windows Server with RRAS LAN routing, or CSR1000v) | Eth0 / Eth1 | 10.0.100.1/24, 10.0.101.1/24 | — | — |

## 6. VLAN Table

| Hyper-V vSwitch | VLAN | Subnet | VMs |
|---|---|---|---|
| LAB-TRUNK (Private) | 100 | 10.0.100.0/24 | DC01, SRV-FS01, CL01, R1 NIC 1 |
| LAB-TRUNK (Private) | 101 | 10.0.101.0/24 | SRV-FS02, R1 NIC 2 |

A Windows router: `Install-WindowsFeature Routing -IncludeManagementTools; Install-RemoteAccess -VpnType RoutingOnly`.

## 7. Configuration Files

| Script | Run on | Purpose |
|---|---|---|
| [scripts/New-LabDfsNamespace.ps1](scripts/New-LabDfsNamespace.ps1) | DC01 | AD sites/subnets, roles check, root shares, namespace, root targets, folder targets, priority |
| [scripts/New-LabDfsReplication.ps1](scripts/New-LabDfsReplication.ps1) | DC01 or SRV-FS01 (RSAT-DFS-Mgmt-Con) | Content shares, staging calculation, replication group, memberships, AD poll |
| [scripts/Get-LabDfsHealth.ps1](scripts/Get-LabDfsHealth.ps1) | Any management host | Backlog, recent DFSR events, HTML health report, optional propagation test |

## 8. Implementation Steps

**Task 1 — Prepare file servers.** On SRV-FS01 and SRV-FS02: bring the data disk online as `E:` (NTFS or ReFS), `Install-WindowsFeature FS-DFS-Replication, FS-DFS-Namespace -IncludeManagementTools`. Copy ~2 GB of sample data (including a few 300–600 MB files) to `E:\Projects` on SRV-FS01 only.

**Task 2 — Namespace.**

```powershell
.\New-LabDfsNamespace.ps1 -Domain corp.example.com -NamespaceServer DC01,SRV-FS02 `
    -FolderTarget '\\SRV-FS01\Projects','\\SRV-FS02\Projects' -WhatIf
```

Run without `-WhatIf`. The script creates site `BR1`, subnets `10.0.100.0/24 → HQ` (renaming *Default-First-Site-Name* is left to you) and `10.0.101.0/24 → BR1`, a site link, the `Files` root share on both namespace servers, the root, and the `Projects` folder with SRV-FS01 as *GlobalHigh* and failback enabled.

> The `Projects` shares must exist before targets are added — Task 3 creates them;
> run Task 3 first if the namespace script warns that a target is unreachable.

**Task 3 — Replication.**

```powershell
.\New-LabDfsReplication.ps1 -PrimaryMember SRV-FS01 -Member SRV-FS02 -ContentPath 'E:\Projects' -WhatIf
.\New-LabDfsReplication.ps1 -PrimaryMember SRV-FS01 -Member SRV-FS02 -ContentPath 'E:\Projects'
```

The script measures the 32 largest files on the primary and sets the staging quota to the larger of that size × 1.5 or 4096 MB.

**Task 4 — Wait for initial replication.** Event **4102** on SRV-FS02 (initial replication started), then **4104** (finished). Backlog should reach 0.

**Task 5 — Test.** On CL01 open `\\corp.example.com\Files\Projects`, check the *DFS* tab (active target SRV-FS01). Create `test.txt`, confirm it appears on SRV-FS02. Shut down SRV-FS01 and reopen — the client fails over to SRV-FS02; restart SRV-FS01 and observe failback.

**Task 6 — Report.** `.\Get-LabDfsHealth.ps1 -GroupName RG-Projects -FolderName Projects -ReportPath C:\Reports -PropagationTest`.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Namespace | `Get-DfsnRoot -Path \\corp.example.com\Files` | DomainV2, Online |
| Root targets | `Get-DfsnRootTarget -Path \\corp.example.com\Files` | DC01 and SRV-FS02 Online |
| Folder targets | `Get-DfsnFolderTarget -Path \\corp.example.com\Files\Projects` | SRV-FS01 GlobalHigh, SRV-FS02 |
| Referral | `dfsdiag /testreferral /dfspath:\\corp.example.com\Files\Projects` | No errors; order HQ target first for HQ clients |
| Membership | `Get-DfsrMembership -GroupName RG-Projects \| ft ComputerName,ContentPath,PrimaryMember,StagingPathQuotaInMB` | Quota ≥ calculated value |
| Backlog | `Get-DfsrBacklog ... -Verbose` | "No backlog" |
| Client | `dfsutil /pktinfo` | Active target marked `ACTIVE` |

## 10. Expected Output

Representative output.

```text
PS C:\> Get-DfsnFolderTarget -Path \\corp.example.com\Files\Projects

Path                               TargetPath           State  ReferralPriorityClass ReferralPriorityRank
----                               ----------           -----  --------------------- --------------------
\\corp.example.com\Files\Projects  \\SRV-FS01\Projects  Online global-high           0
\\corp.example.com\Files\Projects  \\SRV-FS02\Projects  Online sitecost-normal       0
```

```text
PS C:\> Get-DfsrBacklog -GroupName RG-Projects -FolderName Projects -SourceComputerName SRV-FS01 -DestinationComputerName SRV-FS02 -Verbose
VERBOSE: No backlog for the replicated folder named "Projects"
```

```text
Log Name:  DFS Replication
Event ID:  4104
Level:     Information
Message:   The DFS Replication service successfully finished initial replication on the replicated folder
           at local path E:\Projects. ... Replication Group Name: RG-Projects
```

## 11. Troubleshooting Scenarios

**Fault A — DFSR staging quota too small**

- *Break it:* `Set-DfsrMembership -GroupName RG-Projects -FolderName Projects -ComputerName SRV-FS01,SRV-FS02 -StagingPathQuotaInMB 256 -Force`, then copy 1.5 GB containing three 400 MB files into `E:\Projects` on SRV-FS01.
- *Symptoms:* backlog grows and drains very slowly; large files arrive on SRV-FS02 minutes to hours late; DFS Replication log shows event **4202** ("staging space usage is above the high watermark") followed by **4204** (cleanup) repeatedly; files larger than the quota may sit in the backlog.
- *Diagnose:* `Get-DfsrMembership ... StagingPathQuotaInMB` (256); size of the 32 largest files (≈1.2 GB+); `Get-DfsrBacklog` count; `Write-DfsrHealthReport` lists "staging high watermark" warnings.
- *Root cause:* staging cannot hold the files being prepared; DFSR repeatedly purges and re-stages.
- *Fix:* raise the quota above the calculated value (`-StagingPathQuotaInMB 4096` or more) on both members; `Update-DfsrConfigurationFromAD`.

**Fault B — Stale referral to an offline target**

- *Break it:* stop the Server service on SRV-FS01 (`Stop-Service LanmanServer -Force`) *without* marking the target offline; on CL01 keep an Explorer window open in the namespace.
- *Symptoms:* the first access after failure pauses ~30 s and then works through SRV-FS02; after SRV-FS01 returns, CL01 keeps using SRV-FS02 if failback is disabled.
- *Diagnose:* `dfsutil /pktinfo` on CL01 shows SRV-FS02 ACTIVE; `Get-DfsnFolder -Path ... | fl Flags` lacks *Target Failback*.
- *Fix:* `Set-DfsnFolder -Path \\corp.example.com\Files\Projects -EnableTargetFailback $true`; for planned maintenance use `Set-DfsnFolderTarget -State Offline` first, wait the referral TTL, then stop the server.

**Fault C — Client subnet missing from AD sites**

- *Break it:* remove the `10.0.101.0/24` subnet object; add a client in that subnet.
- *Symptoms:* the branch client is referred to SRV-FS01 (GlobalHigh) or random ordering; `nltest /dsgetsite` returns an error or HQ.
- *Fix:* recreate the subnet with `New-ADReplicationSubnet -Name 10.0.101.0/24 -Site BR1`; flush client cache. Reconsider whether GlobalHigh should be SiteCost-based for branch scenarios.

**Fault D — Primary member not set on a new group**

- *Break it:* create the group with `Set-DfsrMembership` without `-PrimaryMember` on any member.
- *Symptoms:* event 4102 on all members and no 4104; nothing replicates.
- *Fix:* set `-PrimaryMember $true` on the authoritative member, `dfsrdiag pollad /member:SRV-FS01`.

## 12. Final Solution

- Namespace `\\corp.example.com\Files` (DomainV2, ABE) on DC01 and SRV-FS02; folder `Projects` → `\\SRV-FS01\Projects` (GlobalHigh) and `\\SRV-FS02\Projects`, failback on ([New-LabDfsNamespace.ps1](scripts/New-LabDfsNamespace.ps1)).
- Replication group `RG-Projects`, replicated folder `Projects`, full mesh (two connections), SRV-FS01 primary, staging quota from the 32-largest-files rule ([New-LabDfsReplication.ps1](scripts/New-LabDfsReplication.ps1)).
- Monitoring with [Get-LabDfsHealth.ps1](scripts/Get-LabDfsHealth.ps1): backlog 0, 4104 events, clean health report.

## 13. Lessons Learned

- AD sites and subnets are part of DFS design — without them, referral ordering cannot be site-aware.
- Mark targets offline before maintenance; referral caches make abrupt removals visible to users.
- Staging quota is the most common DFSR performance problem; size it from the largest files and watch 4202/4204.
- Always pre-seed or choose the primary member deliberately; the PreExisting folder exists because initial sync is authoritative.
- DFSR is not a lock-aware collaboration system; use a single active target per dataset or a collaboration platform.

> **ملاحظة:** ظهور الحدثين 4202 و4204 بشكل متكرر يعني أن منطقة الـ staging صغيرة جداً — زِد قيمة `StagingPathQuotaInMB` على جميع الأعضاء.

## 14. Cleanup and Reset

1. **Undo deliberate faults** from section 11 (staging quota, Server service, AD subnet, primary member).
2. **Checkpoints (fastest).** `Restore-VMCheckpoint -VMName <vm> -Name 'pre-lab-04-02' -Confirm:$false` for DC01, SRV-FS01, SRV-FS02 and CL01 (AD objects created on DC01 are reverted with it only if no other lab ran in between).
3. **Without checkpoints.** `Remove-DfsReplicationGroup -GroupName RG-Projects -RemoveReplicatedFolders -Force`; `Remove-DfsnRoot -Path \\corp.example.com\Files -Force`;
   `Remove-SmbShare -Name Files -Force` on DC01 and SRV-FS02, `Remove-SmbShare -Name Projects -Force` on both file servers; delete `E:\Projects\DfsrPrivate` only after the group is gone.
4. **AD sites.** Remove subnet `10.0.101.0/24`, the site link and site `BR1` if no other lab uses them (`Remove-ADReplicationSubnet`, `Remove-ADReplicationSiteLink`, `Remove-ADReplicationSite`).
5. **Host.** Detach and delete the data VHDX files; delete the GNS3 project if used.
