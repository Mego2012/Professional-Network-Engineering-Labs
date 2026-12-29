# Lab 06-03-03 — Azure Capacity and Storage Operations: Zone-Spread VMSS Flexible, Autoscale, NAT Gateway and Disk Performance

| Item | Value |
|---|---|
| Lab ID | `win-lab-06-03-03-azure-vmss-flex-disk-performance` |
| Track / Module | Windows Server — [06-03 Windows Server VMs in Azure](../../README.md) |
| Level | Intermediate (lab.yaml `level: intermediate`) — production-style capacity and storage operations with injected faults |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | Microsoft Azure (region with three zones); PowerShell 7 + Azure CLI (Cloud Shell is fine) |
| Requirements | Azure subscription with ≥ 8 free BSv2 vCPUs; cost drivers: 3–5 `Standard_B2s_v2` VMs, NAT gateway + public IP, Premium SSD after conversion; cloud lab (emulator topology is a diagram aid only) |
| Exam mapping | AZ-802 3.2.a storage, 3.2.b capacity and scale sets, 3.2.c zones — confirm on learn.microsoft.com |
| Scope | Modern — Windows Server 2025 on Azure IaaS |
| Validation status | Static review — not deployed by the authors; outputs are representative |

## 1. Objective

- Deploy a **VM Scale Set in Flexible orchestration** across zones 1–3 with `platformFaultDomainCount = 1` (maximum spreading).
- Give private subnets an **explicit outbound path** with a NAT gateway and prove why Flexible instances need one.
- Scale manually, then configure **autoscale** on CPU with a cool-down, generate load and observe scale-out and scale-in.
- Convert data disks from Standard SSD to **Premium SSD**, change **host caching**, raise a **performance tier**, and build a **striped Storage Spaces** volume for more IOPS.
- Diagnose four injected faults with an answer key, and meet measurable success criteria.

## 2. Scenario

Corp Example's intranet web tier must survive the loss of a datacenter and absorb month-end peaks without manual work,
and its reporting database VM has outgrown Standard SSD. Security policy forbids public IPs on servers and forbids
relying on Azure's implicit outbound access. You build the web tier as a zone-spread scale set behind a NAT gateway,
add autoscale, and tune the database VM's storage — then you break each part on purpose to practise recovery.

## 3. Required Devices

| Item | Role | Product / SKU | Free option | Qty |
|---|---|---|---|---|
| vmss-web | Web tier | VMSS **Flexible**, `Standard_B2s_v2`, Windows Server 2025 Datacenter smalldisk Gen 2, capacity 2 (autoscale 2–4) | — | 2–4 VMs |
| vm-db01 | Database-style VM | `Standard_B2s_v2` (supports Premium storage), zone = first zone, two 32 GiB data disks | — | 1 |
| nat-lab + pip-nat-lab | Outbound | NAT gateway Standard + Standard public IP | — | 1 |
| ADMIN | Workstation | PowerShell 7 + Az + Bicep CLI, Azure CLI 2.60+ | Cloud Shell | 1 |

**Cost drivers:** VMs while running (the autoscale test runs up to four web instances), NAT gateway per hour and per
GB processed, Premium SSD and a P10 performance tier after Task 7. Deallocate VMs between sessions; the NAT gateway
bills while it exists. Optional: DiskSpd (free, Microsoft, GitHub) for before/after numbers.

## 4. Topology

```mermaid
flowchart TB
    subgraph RG["rg-lab-0603-03 — vnet-lab 10.20.0.0/16"]
        subgraph WEB["snet-web 10.20.2.0/24 (defaultOutboundAccess false)"]
            Z1["web instance<br/>zone 1"]
            Z2["web instance<br/>zone 2"]
            Z3["(scale-out)<br/>zone 3"]
        end
        subgraph DATA["snet-data 10.20.3.0/24 (defaultOutboundAccess false)"]
            DB["vm-db01 10.20.3.10<br/>LUN0 + LUN1 32 GiB → Premium<br/>S: striped (2 columns, 64 KB)"]
        end
        NAT["nat-lab<br/>pip-nat-lab"]
        AS["Autoscale as-vmss-web<br/>min 2 / max 4<br/>CPU > 70 % 5 min → +1<br/>CPU < 30 % 10 min → −1"]
    end
    WEB -- "outbound" --> NAT
    DATA -- "outbound" --> NAT
    NAT --> INET["Internet (Windows activation, updates)"]
    AS -. "controls capacity" .-> WEB
```

## 5. IP Addressing Table

| Resource | Subnet / interface | IPv4 | Notes |
|---|---|---|---|
| snet-web | — | 10.20.2.0/24 | Instances get dynamic IPs from .4 upward |
| snet-data | — | 10.20.3.0/24 | — |
| vm-db01 | nic-vm-db01 | 10.20.3.10 static | No public IP |
| pip-nat-lab | NAT gateway | Azure-assigned (shown as 198.51.100.40) | Shared SNAT address for both subnets |

## 6. VLAN Table

Not applicable — Azure VNets have no VLANs; isolation is by subnet.

## 7. Configuration Files

| File | Runs on | Purpose |
|---|---|---|
| [scripts/main.bicep](scripts/main.bicep) | ARM | NAT gateway, VNet with two private subnets, `vmss-web` (Flexible, zones), `vm-db01` with two data disks |
| [scripts/Set-LabVmssAutoscale.sh](scripts/Set-LabVmssAutoscale.sh) | ADMIN / Cloud Shell | Autoscale setting and two CPU rules |
| [scripts/Start-LabCpuLoad.ps1](scripts/Start-LabCpuLoad.ps1) | Web instances (Run Command) | Detached CPU load to trigger scale-out |
| [scripts/New-LabStripedVolume.ps1](scripts/New-LabStripedVolume.ps1) | vm-db01 (Run Command) | Storage pool + Simple 2-column virtual disk + 64 KB NTFS volume S: |

## 8. Implementation Steps

```powershell
Connect-AzAccount; Set-AzContext -Subscription '<lab subscription>'
$rg = 'rg-lab-0603-03'; $loc = 'westeurope'
New-AzResourceGroup -Name $rg -Location $loc -Tag @{ lab = 'win-lab-06-03-03'; purpose = 'az-802-training' } | Out-Null
```

**Task 1 — Deploy.** Check zone support for the size first, then deploy (the password is prompted, never stored):

```powershell
(Get-AzComputeResourceSku -Location $loc | Where-Object { $_.ResourceType -eq 'virtualMachines' -and $_.Name -eq 'Standard_B2s_v2' }).LocationInfo.Zones
$pw = Read-Host -AsSecureString -Prompt 'labadmin password'
New-AzResourceGroupDeployment -ResourceGroupName $rg -TemplateFile .\scripts\main.bicep -adminPassword $pw
```

If your region offers the size in only two zones, add `-zones @('1','2')`.

**Task 2 — Where did the instances land?** Flexible instances are ordinary VM resources:

```powershell
Get-AzVM -ResourceGroupName $rg | Where-Object { $_.VirtualMachineScaleSet } |
    Format-Table Name, @{ n = 'Zone'; e = { $_.Zones -join ',' } }, @{ n = 'Size'; e = { $_.HardwareProfile.VmSize } }
Get-AzVmss -ResourceGroupName $rg -VMScaleSetName vmss-web | Format-List OrchestrationMode, PlatformFaultDomainCount, Zones, @{ n = 'Capacity'; e = { $_.Sku.Capacity } }
```

**Task 3 — Outbound through the NAT gateway.** On one instance and on vm-db01:

```powershell
$web1 = (Get-AzVM -ResourceGroupName $rg | Where-Object VirtualMachineScaleSet | Select-Object -First 1).Name
foreach ($n in $web1, 'vm-db01') {
    (Invoke-AzVMRunCommand -ResourceGroupName $rg -VMName $n -CommandId RunPowerShellScript -ScriptString `
        '(Invoke-WebRequest -UseBasicParsing https://www.msftconnecttest.com/connecttest.txt).Content; cscript //nologo C:\Windows\System32\slmgr.vbs /xpr').Value[0].Message
}
(Get-AzPublicIpAddress -ResourceGroupName $rg -Name pip-nat-lab).IpAddress
```

Both return `Microsoft Connect Test` and an activated licence. Fault 1 shows what happens without the NAT gateway.

**Task 4 — Manual scale.**

```powershell
$vmss = Get-AzVmss -ResourceGroupName $rg -VMScaleSetName vmss-web
$vmss.Sku.Capacity = 3
Update-AzVmss -ResourceGroupName $rg -VMScaleSetName vmss-web -VirtualMachineScaleSet $vmss | Out-Null
```

Re-run the Task 2 query: the third instance is placed in the zone that had none. Set the capacity back to 2.

**Task 5 — Autoscale.** In Cloud Shell (bash) or a local shell with Azure CLI:

```bash
./scripts/Set-LabVmssAutoscale.sh rg-lab-0603-03 vmss-web
```

**Task 6 — Load test.** Start 20 minutes of CPU load on both instances, then watch:

```powershell
Get-AzVM -ResourceGroupName $rg | Where-Object VirtualMachineScaleSet | ForEach-Object {
    Invoke-AzVMRunCommand -ResourceGroupName $rg -VMName $_.Name -CommandId RunPowerShellScript `
        -ScriptPath .\scripts\Start-LabCpuLoad.ps1 -Parameter @{ Minutes = '20' } -AsJob }
```

```bash
az monitor autoscale show -g rg-lab-0603-03 -n as-vmss-web --query "profiles[0].capacity"
az monitor activity-log list -g rg-lab-0603-03 --offset 1h --query "[?contains(operationName.value,'autoscale')].{time:eventTimestamp,op:operationName.localizedValue,status:status.value}" -o table
```

After roughly 5–10 minutes above 70 % CPU, autoscale adds an instance; about 10 minutes after the load ends it removes
one (cool-down 5 minutes between actions). Record the timestamps for the success criteria.

**Task 7 — Disk SKU, caching and performance tier on vm-db01.**

```powershell
Stop-AzVM -ResourceGroupName $rg -Name vm-db01 -Force                       # deallocate
foreach ($d in 'datadisk-vm-db01-00', 'datadisk-vm-db01-01') {
    New-AzDiskUpdateConfig -SkuName Premium_LRS | Update-AzDisk -ResourceGroupName $rg -DiskName $d | Out-Null
}
New-AzDiskUpdateConfig -Tier P10 | Update-AzDisk -ResourceGroupName $rg -DiskName datadisk-vm-db01-00 | Out-Null
$vm = Get-AzVM -ResourceGroupName $rg -Name vm-db01
Set-AzVMDataDisk -VM $vm -Lun 1 -Caching None | Update-AzVM -ResourceGroupName $rg | Out-Null
Start-AzVM -ResourceGroupName $rg -Name vm-db01
Get-AzDisk -ResourceGroupName $rg | Where-Object Name -like 'datadisk-vm-db01*' | Format-Table Name, @{ n = 'Sku'; e = { $_.Sku.Name } }, Tier, DiskSizeGB, DiskIOPSReadWrite, DiskMBpsReadWrite
```

A 32 GiB Premium disk is a **P4** by size; setting tier **P10** gives it P10 performance (and P10 price) without
growing it. You can go back down to the base tier later (changes of tier are rate-limited — check the current rules).

**Task 8 — Stripe the two disks in Windows.**

```powershell
Invoke-AzVMRunCommand -ResourceGroupName $rg -VMName vm-db01 -CommandId RunPowerShellScript -ScriptPath .\scripts\New-LabStripedVolume.ps1
```

The stripe aggregates both disks' IOPS and throughput — up to the **VM size** limits, which become the next bottleneck
(compare `Standard_B2s_v2` uncached limits in the size documentation with the sum of both disks).

## 9. Verification

**Success criteria** (all must be true):

| # | Criterion | How to measure |
|---|---|---|
| 1 | Two web instances in two different zones, orchestration Flexible | Task 2 queries |
| 2 | Both subnets reach the Internet only through `pip-nat-lab`, no VM has a public IP | Task 3 output; `Get-AzPublicIpAddress -ResourceGroupName $rg` lists only `pip-nat-lab` |
| 3 | Autoscale scaled out to 3 within 15 min of load start and back to 2 within 30 min of load end | Activity-log timestamps from Task 6 |
| 4 | Both vm-db01 data disks `Premium_LRS`, LUN 0 tier `P10`, LUN 1 caching `None` | Task 7 table and `(Get-AzVM …).StorageProfile.DataDisks` |
| 5 | Volume S: is a Simple virtual disk with 2 columns and 64 KB interleave, NTFS 64 KB clusters | `Get-VirtualDisk`, `Get-Volume S \| fl AllocationUnitSize` via Run Command |

## 10. Expected Output

Representative output.

```text
Name                  Zone Size
----                  ---- ----
vmss-web_1a2b3c4d     1    Standard_B2s_v2
vmss-web_5e6f7a8b     2    Standard_B2s_v2
```

```text
Name                Sku         Tier DiskSizeGB DiskIOPSReadWrite DiskMBpsReadWrite
----                ---         ---- ---------- ----------------- -----------------
datadisk-vm-db01-00 Premium_LRS P10          32               500               100
datadisk-vm-db01-01 Premium_LRS P4           32               120                25
```

```text
FriendlyName          : vd-data
ResiliencySettingName : Simple
NumberOfColumns       : 2
Interleave            : 65536
Size                  : 67108864000
```

## 11. Troubleshooting Scenarios

Inject each fault, record symptoms and diagnosis *before* opening the answer.

**Fault 1 — New web instances cannot activate Windows.**
Inject: `$v = Get-AzVirtualNetwork -ResourceGroupName $rg -Name vnet-lab; $v.Subnets[0].NatGateway = $null; $v | Set-AzVirtualNetwork`, then scale to 3.

<details><summary>Answer key</summary>

*Symptoms:* the new instance's `connecttest` call times out, `slmgr /xpr` reports notification mode; existing flows may also stop.
*Diagnosis:* `Get-AzVirtualNetworkSubnetConfig -VirtualNetwork $v -Name snet-web` shows no NAT gateway and `DefaultOutboundAccess` False; Flexible scale-set instances never get implicit outbound access anyway.
*Fix:* re-associate `nat-lab` (`$v.Subnets[0].NatGateway = Get-AzNatGateway -ResourceGroupName $rg -Name nat-lab; $v | Set-AzVirtualNetwork`).

</details>

**Fault 2 — CPU at 100 % for 20 minutes but no scale-out.**
Inject: `az monitor autoscale update -g rg-lab-0603-03 -n as-vmss-web --max-count 2`, then run the load.

<details><summary>Answer key</summary>

*Symptoms:* metric clearly above 70 %; activity log shows autoscale evaluations but no scale action (or a "capacity limited" note).
*Diagnosis:* `az monitor autoscale show … --query profiles[0].capacity` → maximum = minimum = 2.
*Fix:* `--max-count 4`. Other causes to check in real life: vCPU quota exhausted, size not offered in a zone, rule on the wrong metric namespace.

</details>

**Fault 3 — Disk conversion refused.**
Inject: run the Task 7 `Update-AzDisk -SkuName StandardSSD_LRS` back-conversion while vm-db01 is **running**.

<details><summary>Answer key</summary>

*Symptoms:* error that the SKU of an attached disk can only be changed when the VM is deallocated (wording varies).
*Diagnosis:* `Get-AzVM -Status` shows `PowerState/running`.
*Fix:* `Stop-AzVM -Force`, convert, start. Also verify that the VM size supports Premium storage (sizes with `s`) before converting up.

</details>

**Fault 4 — Storage pool script says "Only 0 poolable disk(s)".**
Inject: before Task 8, run [Initialize-LabDataDisk.ps1 from lab 06-03-01](../win-lab-06-03-01-azure-vm-disks-network-basics/scripts/Initialize-LabDataDisk.ps1) on vm-db01.

<details><summary>Answer key</summary>

*Symptoms:* `Get-PhysicalDisk | ft FriendlyName, CanPool, CannotPoolReason` → `Insufficient Capacity` / `In a Pool`-type reasons because the disks now hold partitions.
*Fix:* remove the volumes (`Clear-Disk -Number <n> -RemoveData -RemoveOEM -Confirm:$false`) — data is lost, which is fine on a new disk — then run [New-LabStripedVolume.ps1](scripts/New-LabStripedVolume.ps1).

</details>

## 12. Final Solution

- `vmss-web` Flexible, zones 1–3, FD count 1, capacity 2, autoscale `as-vmss-web` 2–4 on `Percentage CPU`; `snet-web`/`snet-data` private with `nat-lab` — [main.bicep](scripts/main.bicep), [Set-LabVmssAutoscale.sh](scripts/Set-LabVmssAutoscale.sh).
- `vm-db01`: two Premium SSD data disks, LUN 0 tier P10 (ReadOnly), LUN 1 caching None, striped into S: — [New-LabStripedVolume.ps1](scripts/New-LabStripedVolume.ps1).

## 13. Lessons Learned

- VMSS Flexible is the default choice for new scale sets: real VM resources, zone spreading, no implicit outbound.
- Make outbound explicit (NAT gateway) for every private subnet; activation and updates depend on it.
- Autoscale needs headroom: max count, regional quota and zone capacity all cap a scale-out.
- Disk SKU changes need deallocation and a Premium-capable size; performance tiers buy IOPS without buying capacity.
- Striping managed disks adds performance up to the VM size's limits; Azure already provides durability, so Simple resiliency is normal.

## 14. Cleanup and Reset

1. Remove the autoscale setting first if you keep the resource group for a while (otherwise it may scale out again): `az monitor autoscale delete -g rg-lab-0603-03 -n as-vmss-web`.
2. Delete everything: `Remove-AzResourceGroup -Name rg-lab-0603-03 -Force` (scale set, VMs, disks, NAT gateway, public IP, autoscale).
3. Verify: `Get-AzResource -TagName lab -TagValue win-lab-06-03-03` returns nothing; instance NICs and disks were created with `deleteOption: Delete`.
4. To repeat, run Task 1 again.
