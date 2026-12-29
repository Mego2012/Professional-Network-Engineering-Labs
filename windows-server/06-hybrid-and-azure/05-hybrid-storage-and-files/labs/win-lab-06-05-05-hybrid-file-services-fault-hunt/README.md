# Lab 06-05-05 — Hybrid File Services Fault Hunt: Private Endpoint DNS, Storage Firewall, Share RBAC, ACLs, Sync Health, Tiering Recall and a Bad Cutover

| Item | Value |
|---|---|
| Lab ID | `win-lab-06-05-05-hybrid-file-services-fault-hunt` |
| Track / Module | Windows Server — [06-05 Hybrid Storage and Files](../../README.md) |
| Level | 3 Advanced (lab.yaml `level: advanced`) — six injected faults, answer key, measurable success criteria |
| Difficulty | Expert |
| Estimated time | 210 minutes |
| Platforms | Hyper-V, VirtualBox or VMware Workstation (3 VMs) + your own Azure subscription (1 small VM) |
| Requirements | Healthy result of labs 06-05-03 and 06-05-04; Azure subscription; Az PowerShell — section 3 |
| Exam mapping | AZ-802 5.1.a–5.1.f (confirm on learn.microsoft.com) |
| Scope | Modern — Azure Files with private endpoint, AD DS auth and Azure File Sync |
| Validation status | Static review — not executed against a live subscription; outputs are representative |

> **Cost.** A Standard_B2s VM (deallocate it between sessions), one private endpoint (billed per hour and per GB),
> one storage account. Tag `lab=win-lab-06-05-05`; cleanup deletes the resource group.

## 1. Objective

- Work a hybrid file service from the network up: name resolution → network rules → authentication → share level → ACL → sync → data.
- Separate the Azure path (VM-APP01 over a private endpoint) from the on-premises path (public endpoint restricted by IP, Azure File Sync over 443).
- Use sync health, telemetry events 9102/9121/9059 and metrics to diagnose sync and tiering problems.
- Recover data deleted by a bad cutover from a share snapshot and explain how change detection spreads the damage.

### Success criteria (measurable)

| # | Criterion | Evidence you record |
|---|---|---|
| S1 | `Resolve-DnsName stlabhunt<suffix>.file.core.windows.net` on VM-APP01 returns **10.5.110.4** | Output |
| S2 | Both server endpoint and cloud endpoint healthy; last 9102 `HResult 0` in both directions | Event + portal |
| S3 | `fin.user1` writes to `Budget` from CL01 and from VM-APP01; `fin.audit1` read-only | Write test table |
| S4 | No recall storm: *Cloud tiering recall size* metric back to baseline; `LabInventoryScan` gone | Metric chart, `Get-ScheduledTask` |
| S5 | `Archive` restored with the original file count (200) in Azure and on SRV-FS01 | `(Get-ChildItem ... -Recurse -File).Count` |
| S6 | Root-cause table complete: symptom, evidence, layer, fix, prevention for all six faults | Your notes |

## 2. Scenario

Finance moved to Azure Files (lab 06-05-03) with Azure File Sync on SRV-FS01 (lab 06-05-04). This week the team also
added VM-APP01 in Azure, which reads the share through a private endpoint. After a change weekend six symptoms are
reported at once. Management wants service back and a root-cause report.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | DC, DNS | Windows Server 2025 evaluation | 2 / 4 GB | 1 |
| SRV-FS01 | Azure File Sync server endpoint `D:\Finance` (tiering 20 %) | Windows Server 2025 + 20 GB VHDX | 2 / 4 GB | 1 |
| CL01 | User client | Windows 11 Enterprise evaluation | 2 / 4 GB | 1 |
| VM-APP01 | Azure VM, domain-joined through a VPN **or** workgroup with a key-less test using `fin.user1` credentials | Windows Server 2025 Datacenter, Standard_B2s | 2 / 4 GB | 1 |
| AZURE | `rg-lab-06-05-05`: VNet `vnet-lab` 10.5.0.0/16, private endpoint, private DNS zone, storage account `stlabhunt<suffix>` | Azure | — | 1 |

**Requirements (lab.yaml `requirements`):**

- Azure subscription you own; cost drivers above.
- Starting state: healthy result of [06-05-03](../win-lab-06-05-03-identity-based-azure-files-migration/README.md) and [06-05-04](../win-lab-06-05-04-dfsr-to-file-sync-migration/README.md), rebuilt in `rg-lab-06-05-05` with share `finance`, 200 files in `Archive`.
- Windows Server 2025 x2 and Windows 11 Enterprise evaluations; Az PowerShell 12.x+ (`Az.PrivateDns`, `Az.Network`).
- Hypervisor: Hyper-V, VirtualBox or VMware Workstation.

If you cannot connect VM-APP01 to your domain (no VPN), test S3 from VM-APP01 only for name resolution and TCP 445 —
that still proves the private-endpoint path.

## 4. Topology

```mermaid
flowchart LR
    subgraph OP["On-premises 10.0.100.0/24 (NAT public IP 198.51.100.20 in this example)"]
      DC["DC01 .10"]; FS["SRV-FS01 .40<br/>AFS agent"]; CL["CL01 .50"]
    end
    subgraph AZ["rg-lab-06-05-05"]
      subgraph VNET["vnet-lab 10.5.0.0/16"]
        APP["VM-APP01 10.5.100.10<br/>snet-servers"]
        PE["pe-files 10.5.110.4<br/>snet-pe"]
      end
      DNS["Private DNS zone<br/>privatelink.file.core.windows.net<br/>linked to vnet-lab"]
      SA["stlabhunt&lt;suffix&gt;<br/>firewall: selected networks<br/>IP 198.51.100.20 · bypass AzureServices"]
      SSS["sss-lab-06-05-05"]
    end
    APP -- "SMB 445 private" --> PE --> SA
    CL -- "SMB 445 via public endpoint (IP rule)" --> SA
    FS -- "HTTPS 443" --> SSS --> SA
    APP -. resolves .-> DNS
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | Gateway | DNS |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 10.0.100.1 | 127.0.0.1 |
| SRV-FS01 | Ethernet | 10.0.100.40/24 | 10.0.100.1 | 10.0.100.10 |
| CL01 | Ethernet | 10.0.100.50/24 | 10.0.100.1 | 10.0.100.10 |
| Lab NAT | Public | 198.51.100.20 (example — use your real egress IP in the IP rule) | — | — |
| VM-APP01 | NIC | 10.5.100.10/24 (snet-servers) | Azure | Azure-provided (168.63.129.16) |
| pe-files | NIC | 10.5.110.4/24 (snet-pe) | — | — |

## 6. VLAN Table

| Network | Subnet | Use |
|---|---|---|
| On-premises LAB-SW | 10.0.100.0/24 | DC01, SRV-FS01, CL01 |
| snet-servers | 10.5.100.0/24 | VM-APP01 |
| snet-pe | 10.5.110.0/24 | Private endpoint for the `file` sub-resource |

## 7. Configuration Files

| File | Run on | Purpose |
|---|---|---|
| [scripts/Invoke-LabHybridFilesFault.ps1](scripts/Invoke-LabHybridFilesFault.ps1) | SRV-FS01 (instructor) | Injects F1–F6 — **answer key**, supports `-WhatIf` |

## 8. Implementation Steps

### Task 1 — Build the Azure network part

```powershell
$rg='rg-lab-06-05-05'; $loc='westeurope'; $sa='stlabhunt4821'
$vnet = New-AzVirtualNetwork -ResourceGroupName $rg -Name vnet-lab -Location $loc -AddressPrefix 10.5.0.0/16 `
  -Subnet (New-AzVirtualNetworkSubnetConfig -Name snet-servers -AddressPrefix 10.5.100.0/24),
          (New-AzVirtualNetworkSubnetConfig -Name snet-pe -AddressPrefix 10.5.110.0/24) -Tag @{lab='win-lab-06-05-05'}
$acct = Get-AzStorageAccount -ResourceGroupName $rg -Name $sa
$conn = New-AzPrivateLinkServiceConnection -Name pe-files-conn -PrivateLinkServiceId $acct.Id -GroupId file
New-AzPrivateEndpoint -ResourceGroupName $rg -Name pe-files -Location $loc -Subnet ($vnet.Subnets | Where-Object Name -eq snet-pe) -PrivateLinkServiceConnection $conn
$zone = New-AzPrivateDnsZone -ResourceGroupName $rg -Name privatelink.file.core.windows.net
New-AzPrivateDnsVirtualNetworkLink -ResourceGroupName $rg -ZoneName $zone.Name -Name link-vnet-lab -VirtualNetworkId $vnet.Id
# add the A record through a DNS zone group so it follows the endpoint
$cfg = New-AzPrivateDnsZoneConfig -Name files -PrivateDnsZoneId $zone.ResourceId
New-AzPrivateDnsZoneGroup -ResourceGroupName $rg -PrivateEndpointName pe-files -Name default -PrivateDnsZoneConfig $cfg
Update-AzStorageAccountNetworkRuleSet -ResourceGroupName $rg -Name $sa -DefaultAction Deny -Bypass AzureServices `
  -IpRule (@{IPAddressOrRange='198.51.100.20'})   # replace with your egress IP
```

Create VM-APP01 (Standard_B2s, no public IP, connect with Azure Bastion Developer or Run Command).

### Task 2 — Record the healthy baseline

On CL01, VM-APP01 and SRV-FS01 record: `Resolve-DnsName`, `Test-NetConnection -Port 445`, a write test as
`fin.user1`, last 9102 events, *Files not syncing*, *Cloud tiering recall size* and
`(Get-ChildItem \\$sa.file.core.windows.net\finance\Archive -File).Count`. Take a **share snapshot** and VM checkpoints.

### Task 3 — Inject (partner) and hunt

Partner: `.\Invoke-LabHybridFilesFault.ps1 -Fault F1,F2,F3,F4,F5,F6 -StorageAccountName stlabhunt4821`.

Reported symptoms:

1. *VM-APP01's nightly report job: "network path not found" on the share.*
2. *Portal shows the sync group with errors; HQ changes no longer reach Azure.*
3. *Nobody can save anything on F:, from any site.*
4. *Even after #3 is fixed, Finance cannot save in Budget.*
5. *SRV-FS01 data volume is suddenly almost full; nobody added data.*
6. *The Archive folder is empty on F: and, a day later, on SRV-FS01 too.*

Work bottom-up. Suggested evidence per layer:

| Layer | Commands |
|---|---|
| Name resolution | `Resolve-DnsName <account>.file.core.windows.net` (expect a `privatelink` CNAME and 10.5.110.4 inside the VNet) |
| Network rules | `Test-NetConnection -Port 445`; `(Get-AzStorageAccountNetworkRuleSet -ResourceGroupName $rg -Name $sa)` |
| Authentication | `Debug-AzStorageAccountAuth`; `klist` |
| Share level / ACL | `(Get-AzStorageAccount ...).AzureFilesIdentityBasedAuth`; `icacls` |
| Sync | portal sync group, `Get-WinEvent -LogName Microsoft-FileSync-Agent/Telemetry`, `Debug-StorageSyncServer -FileSyncErrorsReport` |
| Tiering | events 9059 (recalls by application), metric *Cloud tiering recall size*, `Get-ScheduledTask` |
| Data | share snapshots (`az storage share list --include-snapshots`), Previous Versions |

### Task 4 — Prove S1–S6 and write the report

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| S1 | `Resolve-DnsName` on VM-APP01 | 10.5.110.4 via `privatelink.file.core.windows.net` |
| Firewall | `Get-AzStorageAccountNetworkRuleSet` | DefaultAction Deny, Bypass AzureServices, your IP rule |
| Share level | `AzureFilesIdentityBasedAuth.DefaultSharePermission` | StorageFileDataSmbShareContributor |
| ACL | `icacls \\<account>.file.core.windows.net\finance\Budget` | No deny ACE |
| Sync | last 9102 both directions | `HResult 0`, `PerItemErrorCount 0` |
| Recall | `Get-ScheduledTask LabInventoryScan` | Not found |
| S5 | `(Get-ChildItem F:\Archive -File).Count` and on `D:\Finance\Archive` | 200 |

## 10. Expected Output

Representative evidence while faults are active:

```text
# VM-APP01, F1 active - public answer, then blocked by the firewall
PS> Resolve-DnsName stlabhunt4821.file.core.windows.net | Select Name, Type, IPAddress
Name                                              Type  IPAddress
stlabhunt4821.file.core.windows.net               CNAME
stlabhunt4821.privatelink.file.core.windows.net   CNAME
file.xxx.store.core.windows.net                   A     20.x.x.x

# After the fix
stlabhunt4821.privatelink.file.core.windows.net   A     10.5.110.4
```

```text
# SRV-FS01, F5 active - Microsoft-FileSync-Agent/Telemetry
Event 9059: Application recall distribution ... ApplicationName: powershell.exe  RecallCount: 200
```

## 11. Troubleshooting Scenarios

<details><summary>Answer key (open after the hunt)</summary>

| Fault | Symptom | Evidence | Layer | Fix | Prevention |
|---|---|---|---|---|---|
| F1 Private DNS zone link removed | VM-APP01 "network path not found" | VM resolves a public IP; firewall denies the VNet (no VNet rule) | DNS | `New-AzPrivateDnsVirtualNetworkLink` for `vnet-lab` | Azure Policy that deploys zone links; DNS check in monitoring |
| F2 Firewall bypass removed | Sync errors, uploads stop; server endpoint health red | Portal error that the storage account is not accessible; 9102 with non-zero HResult; `Bypass None` | Network rules | `Update-AzStorageAccountNetworkRuleSet -Bypass AzureServices` | Change control on network rules; AFS docs list the trusted-services requirement |
| F3 Default share permission = Reader | No writes anywhere | `DefaultSharePermission StorageFileDataSmbShareReader` | Share level | Set back to Contributor | Activity log alert on `Microsoft.Storage/storageAccounts/write` |
| F4 Deny ACE on Budget | Writes fail only in Budget | `icacls` shows `DENY` for `DL-Finance-Modify`; synced from SRV-FS01 | Windows ACL | `icacls D:\Finance\Budget /remove:d CORP\DL-Finance-Modify` (syncs to Azure) | Avoid deny ACEs; ACL reviews |
| F5 Scan task recalls everything | Volume nearly full | 9059 shows `powershell.exe` recalls; *Cloud tiering recall size* spike | Tiering | Delete the task; tiering will re-tier per policy (or `Invoke-StorageSyncCloudTiering`) | Exclude tiered files from scanners/backup (offline attribute); tiering-aware backup |
| F6 Robocopy /MIR from empty source | Archive empty in Azure, later on SRV-FS01 | Deletion happened in the share; change detection (≤ 24 h) propagated it to the server | Data / migration | Restore `Archive` from the share snapshot (Previous Versions or copy from `@GMT-...` path), then `Invoke-AzStorageSyncChangeDetection` | Final Robocopy pass reviewed with `/L` first; snapshots/Azure Backup before cutover |

</details>

## 12. Final Solution

All six faults reversed: zone link restored, `Bypass AzureServices` with the IP rule, default share permission
Contributor, no deny ACE, no recall-causing task, and `Archive` restored with 200 files in Azure and on SRV-FS01.
S1–S6 recorded in the report with prevention measures.

## 13. Lessons Learned

- In Azure, a private endpoint only works if *name resolution* returns its private IP — DNS is the first check.
- Storage firewall changes can silently break Azure File Sync; keep the trusted-services exception.
- Read the two permission layers separately; a share-level downgrade looks like an ACL problem from the client.
- Anything that opens every file (scanners, some backup agents) recalls tiered data.
- A cutover mistake in the cloud share reaches every server endpoint; snapshots before cutover are mandatory.

## 14. Cleanup and Reset

```powershell
Unregister-ScheduledTask -TaskName LabInventoryScan -Confirm:$false -ErrorAction SilentlyContinue
Invoke-StorageSyncFileRecall -Path D:\Finance
Get-AzStorageSyncServerEndpoint -ParentObject $sg | Remove-AzStorageSyncServerEndpoint -Force
Get-AzStorageSyncServer -ParentObject $sss | Unregister-AzStorageSyncServer -Force
Remove-AzResourceGroup -Name rg-lab-06-05-05 -Force
Remove-ADComputer -Identity stlabhunt4821 -Confirm:$false
```

Revert DC01, SRV-FS01 and CL01 to their pre-lab checkpoints.
