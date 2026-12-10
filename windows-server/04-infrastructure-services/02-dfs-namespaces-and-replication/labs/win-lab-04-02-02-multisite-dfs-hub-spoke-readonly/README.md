# Lab 04-02-02 — Multi-Site DFS: Site Costing, Branch Namespace Servers, Hub-and-Spoke Replication, Bandwidth Schedules and Read-Only Replicas

| Item | Value |
|---|---|
| Lab ID | `win-lab-04-02-02-multisite-dfs-hub-spoke-readonly` |
| Track / Module | Windows Server — [04-02 DFS Namespaces and Replication](../../README.md) |
| Level | 2 Intermediate (lab.yaml `level: intermediate`) — DFS designed for three sites and slow WAN links |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | GNS3, EVE-NG, CML (not CML-Free: exceeds the node limit), Hyper-V/VMware for the Windows VMs bridged to the emulator |
| Requirements | Windows Server 2022/2025 evaluation (180-day, free) x4; Windows 11 Enterprise evaluation (90-day, free); Cisco IOSv 15.9 (CML licence or own image) — details in section 3 |
| Exam mapping | Modern: AZ-802 "Implement and configure DFS" (confirm on learn.microsoft.com); Legacy: MCSA 70-740/70-741 "Implement DFS" |
| Scope | Modern — Windows Server 2022/2025 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Model three AD sites with subnets and **costed site links**, and see how a site-costed namespace orders referrals.
- Add a **branch namespace server** so branch clients resolve the namespace locally even when the WAN is down.
- Build DFSR **hub-and-spoke** (no spoke-to-spoke connections), with a business-hours **bandwidth schedule**.
- Use a **read-only replica** for content that branches must never change, and a member that hosts only some replicated folders.
- Apply **file and directory filters**, and verify referrals, backlog and read-only behaviour from the branch.

## 2. Scenario

Corp Example has HQ, branch BR1 (10 Mbit/s WAN, 30 users) and the small depot BR2 (2 Mbit/s, 5 users). Requirements:

- one path `\\corp.example.com\Corp` for everyone; BR1 must still browse the namespace when the WAN is down;
- `Projects` is worked on at HQ and BR1; BR2 does not need it;
- `Policies` is authored only at HQ and must be read-only at BR2 (local edits must not travel back);
- replication may use only part of the WAN between 08:00 and 18:00 on weekdays;
- Outlook archives (`*.pst`), temporary files and `Scratch` folders must never replicate.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | DC, DNS, namespace server (HQ) | Windows Server 2022/2025 | 2 / 4 GB | 1 |
| SRV-FS01 | Hub file server (HQ), DFSR primary | Windows Server 2022/2025 + 20 GB data disk (E:) | 2 / 4 GB | 1 |
| SRV-BR1-FS | Branch file server + namespace server (BR1) | Windows Server 2022/2025 + 20 GB data disk (E:) | 2 / 4 GB | 1 |
| SRV-BR2-FS | Depot file server, read-only Policies (BR2) | Windows Server 2022/2025 + 20 GB data disk (E:) | 2 / 2 GB | 1 |
| CL-BR1 | Branch client with RSAT File Services tools | Windows 11 Pro/Enterprise | 2 / 4 GB | 1 |
| R1 | WAN core with shapers | Cisco IOSv 15.9 | 1 / 512 MB | 1 |
| HQ-SW, BR1-SW | Site LANs | Hyper-V private switch / unmanaged switch | — | 2 |

**Requirements (lab.yaml `requirements`):**

- Windows Server 2022 or 2025 evaluation (180-day, free from the Microsoft Evaluation Center) or licensed media, 4 VMs.
- Each of the three file servers needs a 20 GB data disk (E:).
- Windows 11 Enterprise evaluation (90-day, free) or Windows 11 Pro/Enterprise licence.
- Cisco IOSv 15.9 (CML reference platform image or own licensed image; CML-Free substitutes IOL-XE).
- Emulator: GNS3 2.2 (free), EVE-NG Community (free) or CML 2.x; exceeds the CML-Free node limit (`tools/cml_lab.py plan`).

Checkpoint every VM as `pre-lab-04-02-02` after the domain is built.

## 4. Topology

```text
   HQ 10.0.100.0/24 (HQ-SW)             BR1 10.1.100.0/24 (BR1-SW)
   DC01 .10   SRV-FS01 .40               SRV-BR1-FS .41   CL-BR1 .50
        \        /                             \          /
         Gi0/0 .1 ──────────── R1 ──────────── Gi0/1 .1  (shaped 10 Mbit/s)
                               │
                               Gi0/2 .1 (shaped 2 Mbit/s)
                               │
                       SRV-BR2-FS 10.2.100.41  (BR2)

 Site links: HQ-BR1 cost 100, HQ-BR2 cost 200 (BR1 <-> BR2 only through HQ = 300)
 DFSR RG-Branches: SRV-FS01 <-> SRV-BR1-FS, SRV-FS01 <-> SRV-BR2-FS (no spoke-to-spoke)
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | AD site |
|---|---|---|---|---|
| R1 | Gi0/0 / Gi0/1 / Gi0/2 | 10.0.100.1 / 10.1.100.1 / 10.2.100.1 (/24) | — | — |
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | HQ |
| SRV-FS01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 | HQ |
| SRV-BR1-FS | Ethernet | 10.1.100.41/24 | 10.1.100.1 | BR1 |
| CL-BR1 | Ethernet | 10.1.100.50/24 | 10.1.100.1 | BR1 |
| SRV-BR2-FS | Ethernet | 10.2.100.41/24 | 10.2.100.1 | BR2 |

All hosts use DNS 10.0.100.10 (DC01 uses 127.0.0.1).

## 6. VLAN Table

| VLAN | Name | Subnet | Members |
|---|---|---|---|
| — (untagged) | HQ | 10.0.100.0/24 | DC01, SRV-FS01, R1 Gi0/0 |
| — (untagged) | BR1 | 10.1.100.0/24 | SRV-BR1-FS, CL-BR1, R1 Gi0/1 |
| — (point-to-point) | BR2 | 10.2.100.0/24 | SRV-BR2-FS, R1 Gi0/2 |

## 7. Configuration Files

| File | Run on | Purpose |
|---|---|---|
| [configs/final/R1.cfg](configs/final/R1.cfg) | R1 | Routing and WAN shapers (10 and 2 Mbit/s) |
| [scripts/New-LabHubSpokeReplication.ps1](scripts/New-LabHubSpokeReplication.ps1) | SRV-FS01 | Shares, RG-Branches, hub-and-spoke connections, read-only BR2, filters, schedule |
| [scripts/New-LabMultiSiteNamespace.ps1](scripts/New-LabMultiSiteNamespace.ps1) | DC01 | Sites, subnets, costed links, namespace `\\corp.example.com\Corp` with site costing and a BR1 root target |
| [scripts/Test-LabDfsReferral.ps1](scripts/Test-LabDfsReferral.ps1) | CL-BR1 | Site, reachability and referral cache |

## 8. Implementation Steps

1. **Routing.** Paste [configs/final/R1.cfg](configs/final/R1.cfg) (replace `CHANGE_ME_LAB_ONLY`). Ping DC01 from every site.
2. **Roles.** On SRV-FS01, SRV-BR1-FS, SRV-BR2-FS: data disk online as `E:`, `Install-WindowsFeature FS-DFS-Replication -IncludeManagementTools`; on DC01 and SRV-BR1-FS also `FS-DFS-Namespace`. Join the three servers and CL-BR1 to the domain.
3. **Replication first** (the namespace needs the target shares):

```powershell
# SRV-FS01
.\New-LabHubSpokeReplication.ps1 -WhatIf
.\New-LabHubSpokeReplication.ps1
```

4. **Namespace and sites:**

```powershell
# DC01
.\New-LabMultiSiteNamespace.ps1 -WhatIf
.\New-LabMultiSiteNamespace.ps1
```

5. **Seed data.** Copy sample files into `E:\Projects` and `E:\Policies` on SRV-FS01 — include `notes.tmp`, `mail.pst` and a `Scratch` folder. Wait for events 4102/4104 on the spokes.
6. **Branch tests (CL-BR1):** `.\Test-LabDfsReferral.ps1 -Flush`. Then disconnect R1 Gi0/1 (`shutdown`) and browse `\\corp.example.com\Corp\Projects` again — the BR1 root and folder targets keep working.
7. **Read-only test.** On SRV-BR2-FS create `E:\Policies\local-edit.txt` (allowed locally only by an administrator); confirm it never reaches SRV-FS01 and that the DFS Replication log on SRV-BR2-FS records the discarded change.
8. **Schedule test.** During business hours copy a 200 MB file to `E:\Projects` on SRV-FS01; watch `Get-DfsrBacklog` and R1 `show policy-map interface GigabitEthernet0/1`.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Sites | `Get-ADReplicationSubnet -Filter * \| ft Name,Site` | Three subnets in HQ, BR1, BR2 |
| Site links | `Get-ADReplicationSiteLink -Filter * \| ft Name,Cost,SitesIncluded` | HQ-BR1 100, HQ-BR2 200 |
| Namespace | `Get-DfsnRoot \\corp.example.com\Corp \| fl Flags` | `Site Costing`, `AccessBased Enumeration` |
| Root targets | `Get-DfsnRootTarget \\corp.example.com\Corp` | DC01 and SRV-BR1-FS Online |
| Connections | `Get-DfsrConnection -GroupName RG-Branches` | 4 entries, all with SRV-FS01 on one side |
| Memberships | `Get-DfsrMembership -GroupName RG-Branches \| ft FolderName,ComputerName,ReadOnly,Enabled` | BR2 Policies ReadOnly True; BR2 Projects Enabled False |
| Filters | `Get-DfsReplicatedFolder -GroupName RG-Branches \| ft FolderName,FileNameToExclude,DirectoryNameToExclude` | `~*, *.bak, *.tmp, *.pst` and `Scratch` |
| Schedule | `Get-DfsrGroupSchedule -GroupName RG-Branches` | Weekday detail with the throttled window |
| Referrals | `Test-LabDfsReferral.ps1` on CL-BR1 | SRV-BR1-FS first, then SRV-FS01 (HQ) |
| Filtered files | `Test-Path \\SRV-BR1-FS\Projects\mail.pst` | False |

## 10. Expected Output

Referral cache on CL-BR1 (illustrative, abbreviated):

```text
AD site: BR1
Path                                 Reachable
----                                 ---------
\\corp.example.com\Corp\Projects          True
\\corp.example.com\Corp\Policies          True

Entry: \corp.example.com\Corp\Policies
ShortEntry: \corp.example.com\Corp\Policies
Expires in 1765 seconds
UseCount: 1 Type:0x1 ( DFS )
   0:[\SRV-BR1-FS\Policies] AccessStatus: 0 ( ACTIVE TARGETSET )
   1:[\SRV-FS01\Policies] ( TARGETSET )
   2:[\SRV-BR2-FS\Policies]
```

Memberships:

```text
FolderName ComputerName ContentPath  PrimaryMember ReadOnly Enabled
---------- ------------ -----------  ------------- -------- -------
Projects   SRV-FS01     E:\Projects           True    False    True
Projects   SRV-BR1-FS   E:\Projects          False    False    True
Projects   SRV-BR2-FS                        False    False   False
Policies   SRV-FS01     E:\Policies           True    False    True
Policies   SRV-BR1-FS   E:\Policies          False    False    True
Policies   SRV-BR2-FS   E:\Policies          False     True    True
```

## 11. Troubleshooting Scenarios

| # | Break it | Symptom | Diagnose | Fix |
|---|---|---|---|---|
| A | `Set-DfsnRoot -Path \\corp.example.com\Corp -EnableSiteCosting $false` | BR2 clients sometimes get SRV-BR1-FS (two WAN hops) | Referral order random outside the site; `Get-DfsnRoot` flags | Re-enable site costing |
| B | Remove subnet `10.1.100.0/24` | CL-BR1 referrals start with HQ or random targets; logon to the HQ DC | `nltest /dsgetsite` fails; Netlogon event 5807 on DCs | Recreate the subnet, flush cache |
| C | `Add-DfsrConnection -GroupName RG-Branches -SourceComputerName SRV-BR1-FS -DestinationComputerName SRV-BR2-FS` | Policies changes reach BR2 by two paths; WAN BR1-BR2 used | `Get-DfsrConnection` shows a spoke-to-spoke pair | `Remove-DfsrConnection` for both directions |
| D | `Set-DfsrMembership ... -ComputerName SRV-BR2-FS -FolderName Policies -ReadOnly $false -Force` | A local edit at BR2 overwrites the HQ policy | Membership `ReadOnly False`; file history | Set ReadOnly back; restore the HQ version from `ConflictAndDeleted` or backup |
| E | Business-hours level `0` | No replication 08:00–18:00, backlog grows all day | `Get-DfsrGroupSchedule`; backlog drops after 18:00 | Use a throttled level instead of 0 |
| F | Stop `Dfs` (DFS Namespace) service on SRV-BR1-FS while WAN is down | Branch cannot browse `\\corp.example.com\Corp` | Only one reachable root target; `Get-DfsnRootTarget` | Start the service; consider a second branch namespace server |

## 12. Final Solution

The scripts plus [configs/final/R1.cfg](configs/final/R1.cfg) give the final state: sites HQ/BR1/BR2 with costed links; `\\corp.example.com\Corp` (DomainV2, site costing, ABE) on DC01 and SRV-BR1-FS; folders `Projects` (HQ, BR1) and `Policies` (HQ, BR1, BR2) with failback; RG-Branches hub-and-spoke from SRV-FS01, BR2 read-only for Policies and outside Projects; filters for temporary, backup and PST files and `Scratch`; weekday business-hours throttling.

## 13. Lessons Learned

- Site costing only works if every client subnet is in AD; check `nltest /dsgetsite` before blaming DFS.
- A branch namespace server keeps the namespace browsable when the WAN fails — targets alone are not enough.
- Hub-and-spoke keeps replication predictable on slow links; full mesh across many branches multiplies traffic.
- Read-only replicas protect authoritative content; local changes are discarded, not merged.
- Filters are per replicated folder and apply to new and existing files; never replicate PST or open database files.
- A bandwidth schedule level of `0` stops replication — throttling is usually what you want.

## 14. Cleanup and Reset

1. **Checkpoints (fastest).** Revert every VM to `pre-lab-04-02-02`.
2. **Without checkpoints.** `Remove-DfsReplicationGroup -GroupName RG-Branches -RemoveReplicatedFolders -Force`; `Remove-DfsnRoot -Path \\corp.example.com\Corp -Force`;
   remove shares `Corp` (DC01, SRV-BR1-FS), `Projects` and `Policies` on the file servers (`Remove-SmbShare -Force`).
3. **AD.** Remove site links HQ-BR1/HQ-BR2, subnets 10.1.100.0/24 and 10.2.100.0/24, sites BR1/BR2; rename HQ back to `Default-First-Site-Name` only if other labs expect it.
4. **R1.** No persistent state needed; erase the startup configuration or delete the emulator project.
