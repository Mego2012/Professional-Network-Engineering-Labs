# Lab 06-03-01 — Azure Windows Server VM Basics: Bicep Deployment, Static Private IP, Data Disks, Snapshot and Resize

| Item | Value |
|---|---|
| Lab ID | `win-lab-06-03-01-azure-vm-disks-network-basics` |
| Track / Module | Windows Server — [06-03 Windows Server VMs in Azure](../../README.md) |
| Level | Fundamentals (lab.yaml `level: fundamentals`) — first Azure VM built and operated from code |
| Difficulty | Intermediate |
| Estimated time | 120 minutes (deployment ≈ 10 minutes) |
| Platforms | Microsoft Azure (your own subscription); learner workstation with PowerShell 7 |
| Requirements | Azure subscription (free credit or pay-as-you-go); Az PowerShell + Bicep CLI; cost drivers: one `Standard_B2s_v2` VM while running, two Standard SSD disks, one snapshot; cloud lab (emulator topology is a diagram aid only) |
| Exam mapping | AZ-802 3.2.a storage, 3.2.b capacity/resizing, 3.2.e VM network configuration — confirm on learn.microsoft.com |
| Scope | Modern — Windows Server 2025 on Azure IaaS |
| Validation status | Static review — not deployed by the authors; outputs are representative |

## 1. Objective

- Deploy a Windows Server 2025 VM from a Bicep template into a tagged resource group, with **no public IP**.
- Read the VM's NIC configuration and change its private IP allocation **in Azure**, not inside Windows.
- Use **Run Command** to work inside the guest without RDP.
- Initialize a new data disk, attach a second disk on a chosen LUN with a chosen caching mode, and expand a data disk online.
- Take an **incremental snapshot** and explain what it is (and is not) good for.
- List sizes available to the VM, check vCPU quota and resize the VM within a compatible size.

## 2. Scenario

Corp Example is moving its first line-of-business server to Azure. The cloud team wants every VM to be deployed from
code, to have a predictable private address that firewall rules can reference, to keep application data off the
OS disk, and to be resized without surprises when the application grows. Before writing the production templates
you build the pattern on a single lab VM, and you prove that you can administer it without opening RDP to the
Internet.

## 3. Required Devices

| Item | Role | Product / SKU | Free option | Qty |
|---|---|---|---|---|
| Azure subscription | Hosts all resources | Free account or pay-as-you-go | Free credit covers this lab if you clean up | 1 |
| ADMIN | Learner workstation | Windows/macOS/Linux with PowerShell 7.2+, `Az` module, Bicep CLI | All free | 1 |
| vm-ws01 | Lab VM | `Standard_B2s_v2` (2 vCPU, 8 GiB, **no temp disk**), Windows Server 2025 Datacenter Marketplace image (`2025-datacenter-smalldisk-g2`, 30 GiB OS disk) | Licence included in the hourly price | 1 |
| Managed disks | OS + data | Standard SSD LRS: OS 30 GiB, data 32 GiB (LUN 0), data 16 GiB (LUN 1) | — | 3 |
| vnet-lab / NSG | Network | VNet and NSG are free | — | 1 each |

**Cost drivers:** VM compute (per second while running — deallocate between sessions), managed disks (billed even
when the VM is deallocated), incremental snapshot (per used GiB). Check the image SKU in your region first:
`Get-AzVMImageSku -Location <region> -PublisherName MicrosoftWindowsServer -Offer WindowsServer | Where Skus -like '2025*'`.

## 4. Topology

```mermaid
flowchart LR
    ADMIN["ADMIN workstation<br/>PowerShell 7 + Az"] -- "HTTPS to Azure Resource Manager<br/>(deploy, Run Command)" --> ARM["Azure Resource Manager"]
    subgraph RG["rg-lab-0603-01 (tag lab=win-lab-06-03-01)"]
        subgraph VNET["vnet-lab 10.20.0.0/16"]
            subgraph SN["snet-servers 10.20.1.0/24 — NSG nsg-snet-servers"]
                VM["vm-ws01<br/>nic-vm-ws01 10.20.1.10 (Static)<br/>no public IP"]
            end
        end
        OS["osdisk-vm-ws01<br/>StandardSSD 30→64 GiB<br/>ReadWrite"]
        D0["datadisk-vm-ws01-00<br/>LUN 0, 32→48 GiB, ReadOnly"]
        D1["datadisk-vm-ws01-01<br/>LUN 1, 16 GiB, None"]
        SNAP["snap-data00-before<br/>incremental"]
    end
    ARM --> RG
    VM --- OS
    VM --- D0
    VM --- D1
    D0 -. snapshot .-> SNAP
```

## 5. IP Addressing Table

| Resource | Interface / config | IPv4 | Assigned by | Notes |
|---|---|---|---|---|
| vnet-lab | address space | 10.20.0.0/16 | Bicep | Reserved for Azure in the corp IPAM |
| snet-servers | subnet | 10.20.1.0/24 | Bicep | Usable 10.20.1.4–10.20.1.254 (Azure reserves .0–.3 and .255) |
| vm-ws01 | nic-vm-ws01 / ipconfig1 | 10.20.1.10/24 | Azure DHCP, allocation **Static** on the NIC | Windows NIC stays on DHCP |
| vm-ws01 | default gateway | 10.20.1.1 | Azure | Implicit subnet gateway |
| vm-ws01 | DNS | 168.63.129.16 | Azure-provided DNS | Default for the VNet |

## 6. VLAN Table

Not applicable — Azure virtual networks have no VLANs; segmentation is by subnet and NSG (table in section 5).

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/main.bicep](scripts/main.bicep) | Azure Resource Manager | NSG, VNet/subnet, NIC with static IP 10.20.1.10, Trusted Launch VM, OS disk + 32 GiB data disk (LUN 0, ReadOnly), boot diagnostics |
| [scripts/Deploy-LabVm.ps1](scripts/Deploy-LabVm.ps1) | ADMIN | Tagged resource group + deployment; password via `Read-Host -AsSecureString` |
| [scripts/Initialize-LabDataDisk.ps1](scripts/Initialize-LabDataDisk.ps1) | vm-ws01 (Run Command) | Initialize every RAW disk (GPT, NTFS, letters from F:) |
| [scripts/Expand-LabVolume.ps1](scripts/Expand-LabVolume.ps1) | vm-ws01 (Run Command) | Rescan and extend partitions after disk expansion |

## 8. Implementation Steps

All commands run on ADMIN in PowerShell 7 unless stated. Set two variables first:

```powershell
Connect-AzAccount
Set-AzContext -Subscription '<your subscription>'
$rg = 'rg-lab-0603-01'; $loc = 'westeurope'   # pick a region close to you that offers Standard_B2s_v2
```

**Task 1 — Deploy.** Preview, then deploy:

```powershell
cd .\scripts
.\Deploy-LabVm.ps1 -ResourceGroupName $rg -Location $loc -WhatIf
.\Deploy-LabVm.ps1 -ResourceGroupName $rg -Location $loc
Get-AzResource -ResourceGroupName $rg | Format-Table Name, ResourceType
```

Note the `deleteOption: 'Delete'` on the disks and NIC in `main.bicep`: deleting the VM will also delete them, so no
orphaned disks keep costing money.

**Task 2 — Inspect the NIC.** Read the IP configuration and prove Windows uses DHCP:

```powershell
$nic = Get-AzNetworkInterface -ResourceGroupName $rg -Name nic-vm-ws01
$nic.IpConfigurations | Format-Table Name, PrivateIpAddress, PrivateIpAllocationMethod
Invoke-AzVMRunCommand -ResourceGroupName $rg -VMName vm-ws01 -CommandId RunPowerShellScript `
    -ScriptString 'Get-NetIPConfiguration | Format-List InterfaceAlias, IPv4Address, IPv4DefaultGateway, DNSServer; (Get-NetIPInterface -AddressFamily IPv4 | Where-Object InterfaceAlias -like "Ethernet*").Dhcp'
```

The guest shows `10.20.1.10` and `Dhcp : Enabled`: Azure DHCP hands out the address that the NIC resource reserves.

**Task 3 — Change the static IP the right way.** Move the VM to `10.20.1.20` in Azure, restart nothing, and watch the
guest renew:

```powershell
$nic.IpConfigurations[0].PrivateIpAddress = '10.20.1.20'
Set-AzNetworkInterface -NetworkInterface $nic | Out-Null
Start-Sleep -Seconds 60
Invoke-AzVMRunCommand -ResourceGroupName $rg -VMName vm-ws01 -CommandId RunPowerShellScript -ScriptString '(Get-NetIPAddress -AddressFamily IPv4 -InterfaceAlias Ethernet*).IPAddress'
```

Changing the private IP makes Azure restart the NIC; expect a short disconnection. Put it back to `10.20.1.10` the same way.

**Task 4 — Initialize the data disk.** The LUN 0 disk is RAW until Windows initializes it:

```powershell
Invoke-AzVMRunCommand -ResourceGroupName $rg -VMName vm-ws01 -CommandId RunPowerShellScript -ScriptPath .\Initialize-LabDataDisk.ps1
```

**Task 5 — Attach a second disk with caching None on LUN 1.**

```powershell
$vm   = Get-AzVM -ResourceGroupName $rg -Name vm-ws01
$cfg  = New-AzDiskConfig -Location $vm.Location -CreateOption Empty -DiskSizeGB 16 -SkuName StandardSSD_LRS -Tag @{ lab = 'win-lab-06-03-01' }
$disk = New-AzDisk -ResourceGroupName $rg -DiskName datadisk-vm-ws01-01 -Disk $cfg
$vm   = Add-AzVMDataDisk -VM $vm -Name $disk.Name -ManagedDiskId $disk.Id -Lun 1 -CreateOption Attach -Caching None
Update-AzVM -ResourceGroupName $rg -VM $vm | Out-Null
Invoke-AzVMRunCommand -ResourceGroupName $rg -VMName vm-ws01 -CommandId RunPowerShellScript -ScriptPath .\Initialize-LabDataDisk.ps1
```

Caching `None` is what you would choose for a log volume or for NTDS/SYSVOL on a domain controller.

**Task 6 — Snapshot, then expand the LUN 0 disk online.**

```powershell
$d0 = Get-AzDisk -ResourceGroupName $rg -DiskName datadisk-vm-ws01-00
$sc = New-AzSnapshotConfig -SourceUri $d0.Id -Location $d0.Location -CreateOption Copy -Incremental -Tag @{ lab = 'win-lab-06-03-01' }
New-AzSnapshot -ResourceGroupName $rg -SnapshotName snap-data00-before -Snapshot $sc | Out-Null
New-AzDiskUpdateConfig -DiskSizeGB 48 | Update-AzDisk -ResourceGroupName $rg -DiskName datadisk-vm-ws01-00 | Out-Null
Invoke-AzVMRunCommand -ResourceGroupName $rg -VMName vm-ws01 -CommandId RunPowerShellScript -ScriptPath .\Expand-LabVolume.ps1
```

If Azure answers that the disk cannot be resized while attached, your region or disk combination does not support
online expansion yet: deallocate the VM (`Stop-AzVM -Force`), resize, start it and run the script again.

**Task 7 — Expand the OS disk (offline).** The OS disk can only grow while the VM is deallocated:

```powershell
Stop-AzVM -ResourceGroupName $rg -Name vm-ws01 -Force
New-AzDiskUpdateConfig -DiskSizeGB 64 | Update-AzDisk -ResourceGroupName $rg -DiskName osdisk-vm-ws01 | Out-Null
Start-AzVM -ResourceGroupName $rg -Name vm-ws01
Invoke-AzVMRunCommand -ResourceGroupName $rg -VMName vm-ws01 -CommandId RunPowerShellScript -ScriptPath .\Expand-LabVolume.ps1
```

On Marketplace images the recovery partition can sit after C:; if `C:` does not grow, look at
`Get-Partition -DiskNumber 0` — the script only extends a partition that has free space directly behind it.

**Task 8 — Capacity: sizes, quota, resize.**

```powershell
Get-AzVMSize -ResourceGroupName $rg -VMName vm-ws01 | Where-Object Name -match '^Standard_(B2|D2s_v5|D2as_v5)' |
    Format-Table Name, NumberOfCores, MemoryInMB, MaxDataDiskCount, ResourceDiskSizeInMB
Get-AzVMUsage -Location $loc | Where-Object { $_.Name.LocalizedValue -match 'Total Regional vCPUs|DSv5|BSv2' } |
    Format-Table @{ n = 'Quota'; e = { $_.Name.LocalizedValue } }, CurrentValue, Limit
$vm = Get-AzVM -ResourceGroupName $rg -Name vm-ws01
$vm.HardwareProfile.VmSize = 'Standard_D2s_v5'
Update-AzVM -ResourceGroupName $rg -VM $vm      # the VM restarts
```

`ResourceDiskSizeInMB` = 0 for both sizes: you stay in the "no temp disk" world, which is why this resize is allowed
(see section 11, fault B). Resize back to `Standard_B2s_v2` to save cost.

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Tags | `(Get-AzResourceGroup $rg).Tags` | `lab = win-lab-06-03-01` |
| No public IP | `Get-AzPublicIpAddress -ResourceGroupName $rg` | Nothing returned |
| NIC | `(Get-AzNetworkInterface -ResourceGroupName $rg -Name nic-vm-ws01).IpConfigurations.PrivateIpAllocationMethod` | `Static` |
| Disks | `(Get-AzVM -ResourceGroupName $rg -Name vm-ws01).StorageProfile.DataDisks \| ft Lun, Name, Caching, DiskSizeGB` | LUN 0 ReadOnly 48, LUN 1 None 16 |
| Guest volumes | Run Command `Get-Volume` | C: ≈ 64 GiB, F: ≈ 48 GiB, G: ≈ 16 GiB |
| Snapshot | `Get-AzSnapshot -ResourceGroupName $rg \| ft Name, Incremental, DiskSizeGB` | `snap-data00-before`, `True`, 32 |
| Size | `(Get-AzVM -ResourceGroupName $rg -Name vm-ws01).HardwareProfile.VmSize` | The size you chose last |

## 10. Expected Output

Representative output.

```text
PS> $nic.IpConfigurations | Format-Table Name, PrivateIpAddress, PrivateIpAllocationMethod

Name      PrivateIpAddress PrivateIpAllocationMethod
----      ---------------- -------------------------
ipconfig1 10.20.1.10       Static
```

```text
PS> Invoke-AzVMRunCommand ... -ScriptPath .\Initialize-LabDataDisk.ps1   (Value[0].Message)
Disk 2 (32 GiB) -> F:

DriveLetter FileSystemLabel SizeGiB
----------- --------------- -------
          C Windows            29.4
          F Data2              32.0
```

```text
PS> (Get-AzVM -ResourceGroupName rg-lab-0603-01 -Name vm-ws01).StorageProfile.DataDisks | ft Lun, Name, Caching, DiskSizeGB

Lun Name                Caching  DiskSizeGB
--- ----                -------  ----------
  0 datadisk-vm-ws01-00 ReadOnly         48
  1 datadisk-vm-ws01-01 None             16
```

## 11. Troubleshooting Scenarios

**Fault A — Static IP typed inside Windows**

- *Break it (lab only):* with Run Command set `New-NetIPAddress -InterfaceAlias 'Ethernet' -IPAddress 10.20.1.99 -PrefixLength 24 -DefaultGateway 10.20.1.1` (or whatever the alias is).
- *Symptoms:* the VM still runs, but anything that targets 10.20.1.10 fails; after a restart the guest may lose its gateway and DNS, and later Run Command calls can time out because the agent cannot reach 168.63.129.16.
- *Diagnose:* `Get-AzNetworkInterface` shows 10.20.1.10; the guest shows 10.20.1.99 with `Dhcp Disabled`. Boot diagnostics/serial console still work.
- *Fix:* serial console → SAC → `cmd` channel → `powershell -c "Set-NetIPInterface -InterfaceAlias Ethernet -Dhcp Enabled; Set-DnsClientServerAddress -InterfaceAlias Ethernet -ResetServerAddresses"`, or the portal's *Reset configuration*. Lesson: set addresses on the NIC resource only.

**Fault B — Resize into a size with a temp disk**

- *Break it:* try `Standard_D2ds_v5` (`d` = local temp disk) on vm-ws01.
- *Symptoms:* the update fails with an error stating that resizing between sizes with and without a local temp disk is not allowed.
- *Diagnose:* compare `ResourceDiskSizeInMB` in `Get-AzVMSize`.
- *Fix:* stay within the same temp-disk category, or create a new VM from a snapshot of the OS disk.

**Fault C — Disk "missing" after attach**

- *Break it:* attach another empty disk and skip the initialization script.
- *Symptoms:* no new drive letter; `Get-Disk` shows the disk `RAW`, `Offline` may also appear if SAN policy is OfflineShared.
- *Fix:* `Set-Disk -IsOffline $false` if needed, then run [Initialize-LabDataDisk.ps1](scripts/Initialize-LabDataDisk.ps1).

**Fault D — OS disk resize refused**

- *Break it:* run `Update-AzDisk` on `osdisk-vm-ws01` while the VM is running.
- *Symptoms:* error that the disk is attached to a running VM / operation not allowed.
- *Fix:* `Stop-AzVM -Force` (deallocate), resize, start, extend C:.

## 12. Final Solution

- `rg-lab-0603-01` with tags; `vnet-lab` 10.20.0.0/16, `snet-servers` 10.20.1.0/24 with `nsg-snet-servers`; `vm-ws01` (Trusted Launch, Gen 2) without public IP, `nic-vm-ws01` static 10.20.1.10 — [main.bicep](scripts/main.bicep).
- OS disk 64 GiB (ReadWrite), LUN 0 48 GiB ReadOnly (F:), LUN 1 16 GiB None (G:), incremental snapshot `snap-data00-before`.
- Size `Standard_B2s_v2` (or `Standard_D2s_v5` if you kept the resize).

## 13. Lessons Learned

- Every VM part is an Azure resource; set `deleteOption` or clean up disks/NICs/public IPs yourself.
- Private IPs are set on the NIC (Dynamic/Static); inside Windows the adapter stays on DHCP.
- Run Command and the serial console make "no public IP" practical from day one.
- Data disks grow online in most cases; the OS disk grows only when deallocated; Windows must still extend the partition.
- Caching is per disk: ReadOnly for read-heavy data, None for write-heavy logs and AD DS data.
- Snapshots are fast, incremental and cheap, but they are not backups.
- A resize restarts the VM, is limited by the hardware cluster, quota and VM features, and cannot cross the temp-disk boundary on Windows.

## 14. Cleanup and Reset

1. Delete everything the lab created (disks, snapshot, NIC, VNet, NSG, VM) in one step:
   `Remove-AzResourceGroup -Name rg-lab-0603-01 -Force` (or `az group delete -n rg-lab-0603-01 --yes --no-wait`).
2. Check for leftovers that may live elsewhere: `Get-AzResource -TagName lab -TagValue win-lab-06-03-01` must return nothing,
   and the automatically created `NetworkWatcherRG` may stay (it is free).
3. To repeat the lab, run Task 1 again; the template recreates the initial state.
