# Module 06-03 — Windows Server VMs in Azure: Disks, Capacity, Availability, Secure Access and Networking

**Scope:** Modern — Windows Server 2022/2025 on Microsoft Azure IaaS; AZ-802 objective 3.2 *Manage Windows Server
VMs in Azure* (3.2.a–3.2.e). There is no legacy MCSA equivalent: Azure IaaS administration was never part of
70-740/741/742.

> **Cost warning.** Every lab in this module creates real resources in **your own Azure subscription** (free
> account credit or pay-as-you-go). Each lab lists its cost drivers, uses the smallest practical sizes, tags
> resources with `lab=<lab-id>` and deletes its resource group in *14. Cleanup and Reset*. VMs bill per second while
> *running* and still bill for disks and public IPs while *deallocated*. Prices and SKU availability change by
> region; check the [Azure pricing calculator](https://azure.microsoft.com/pricing/calculator/) first.

A Windows Server VM in Azure is still Windows Server — the same roles, PowerShell and event logs — but the
*virtual hardware* is no longer yours. Disks are managed resources with their own SKU and performance limits,
the VM size decides almost every ceiling, placement against hardware failure is a deployment-time decision,
administrative ports are an attack surface that should never face the Internet, and the network card is an
Azure resource whose IP settings you change in Azure, not inside Windows. This module explains those rules
and the tools you use to operate and repair such VMs.

## Learning Objectives

- Choose OS and data disk types, sizes, host caching and encryption options; attach, initialize, expand and convert managed disks; take incremental snapshots (3.2.a).
- Read a VM size name, find sizes available for a VM, resize it safely (including the temp-disk and generation rules), check vCPU quota, and run a VM Scale Set in *Flexible* orchestration with autoscale rules (3.2.b).
- Place VMs in availability sets (fault/update domains) or availability zones, explain the SLA tiers and why a VM cannot be moved into a set after creation (3.2.c).
- Remove public management ports with **Azure Bastion** (Developer, Basic, Standard, Premium), and grant time-boxed RDP with **just-in-time VM access** in Microsoft Defender for Cloud (3.2.d).
- Configure NICs, static private IPs, secondary NICs, NSGs and application security groups, accelerated networking, VNet/NIC DNS servers and explicit outbound access (3.2.e).
- Repair an unreachable VM with boot diagnostics, the serial console (SAC), Run Command, *Reset password/Reset configuration* and Network Watcher, without opening RDP to the Internet.

## Exam Mapping

| Track | Objective | Coverage in this module |
|---|---|---|
| **AZ-802** 3.2.a | Manage storage for Windows Server VMs in Azure | Disk types, caching, LUNs, expansion, SKU change, snapshots, SSE / encryption at host |
| **AZ-802** 3.2.b | Manage capacity, including resizing and VM scale sets | Size families, resize rules, quota, VMSS Flexible, autoscale |
| **AZ-802** 3.2.c | Manage availability sets and zones | Fault/update domains, zonal placement, SLA, zone-aware dependencies |
| **AZ-802** 3.2.d | Manage just-in-time (JIT) VM access and Azure Bastion | Bastion SKUs and subnet, native client, JIT policy and requests |
| **AZ-802** 3.2.e | Manage Azure Virtual Machines network configuration | NIC/IP configs, NSG/ASG, accelerated networking, DNS, outbound access, Network Watcher |
| Legacy (70-740/741/742, retired 2021-01-31) | — | No equivalent; on-premises Hyper-V counterparts are in [04-04 Hyper-V](../../04-infrastructure-services/04-hyper-v/README.md) |

Confirm the current objective wording on the official AZ-802 exam page on learn.microsoft.com.
Related modules: [06-01 Hybrid Identity](../01-hybrid-identity/README.md) (domain controllers on Azure VMs),
[06-04 Hybrid Networking](../04-hybrid-networking/README.md) (VNets, VPN, hybrid DNS),
[06-05 Hybrid Storage and Files](../05-hybrid-storage-and-files/README.md) (encryption at host, Azure Files).

## Key Concepts

### 1. Anatomy of an Azure VM

```mermaid
flowchart LR
    subgraph RG["Resource group rg-lab-0603 (tag lab=...)"]
        VM["Virtual machine vm-ws01<br/>size Standard_B2s_v2<br/>Trusted Launch, Gen 2"]
        OS["Managed disk (OS)<br/>StandardSSD_LRS, ReadWrite cache"]
        DD["Managed disk (data, LUN 0)<br/>ReadOnly / None cache"]
        NIC["NIC nic-vm-ws01<br/>ipconfig1 10.20.1.10 Static"]
        NSG["NSG nsg-snet-servers"]
        VNET["VNet vnet-lab 10.20.0.0/16<br/>snet-servers 10.20.1.0/24"]
        PIP["Public IP (optional)<br/>Standard, static"]
    end
    VM --- OS
    VM --- DD
    VM --- NIC
    NIC --- VNET
    NSG -. "associated to subnet and/or NIC" .- VNET
    PIP -. "only if really needed" .- NIC
```

Every box is a separate Azure resource with its own lifecycle. Deleting a VM does **not** delete its disks, NIC or
public IP unless their `deleteOption` is `Delete` — a common source of orphaned cost. Inside the guest, the
**Azure VM Agent** (`WindowsAzureGuestAgent`) runs extensions such as Run Command and password reset; it talks to the
platform through the virtual IP **168.63.129.16**, which must never be blocked by Windows Firewall or an NSG.

### 2. Storage for Windows Server VMs (3.2.a)

| Disk | Typical drive | Persistent | Notes |
|---|---|---|---|
| OS disk | `C:` | Yes | Managed disk; default caching ReadWrite; Marketplace *smalldisk* images start at 30 GiB |
| Data disks | `F:`… | Yes | Attached on a **LUN**; maximum count set by the VM size; must be initialized in Windows |
| Temporary disk | `D:` | **No** | Local to the physical host; only on sizes with `d` in the name (for example `D2ds_v5`); erased on deallocation, redeploy or host move; holds `pagefile.sys` |

| Managed disk type | OS disk? | Performance model | Use |
|---|---|---|---|
| Standard HDD (`Standard_LRS`) | Yes | Low, variable | Archive, dev/test that is rarely used |
| Standard SSD (`StandardSSD_LRS`/`_ZRS`) | Yes | Moderate, size-based | Labs, light servers, web front ends |
| Premium SSD (`Premium_LRS`/`_ZRS`) | Yes | Provisioned per size tier (P10, P20…); optional higher *performance tier*; bursting on small tiers | Production servers, AD DS data, SQL |
| Premium SSD v2 (`PremiumV2_LRS`) | **No** | IOPS and throughput set independently of capacity | Databases needing fine-grained performance |
| Ultra Disk (`UltraSSD_LRS`) | **No** | Highest, adjustable online | Transaction-heavy databases |

**Host caching.** `ReadWrite` (OS disk default), `ReadOnly` (read-heavy data) or `None` (write-heavy logs). For a
domain controller the NTDS database and SYSVOL go on a data disk with caching **None** so that Active Directory's
write-through guarantees hold. Premium SSD v2 and Ultra do not support host caching. Changing the caching of a disk
briefly detaches and reattaches it, so plan it like a maintenance action.

**Growing disks.** Disks can grow but never shrink. A data disk can usually be expanded while the VM runs
(*expand without downtime*; a few combinations — crossing the 4 TiB boundary on Standard/Premium SSD, some disk
types — still need the disk detached or the VM deallocated). The OS disk is expanded with the VM **deallocated**.
After any expansion you still extend the partition inside Windows (`Resize-Partition`).

**Changing the disk type** (for example Standard SSD → Premium SSD) is done on the disk resource; for most
transitions the VM must be deallocated, and the VM size must support the target type (sizes with `s` support Premium).

**Snapshots and images.** A snapshot is a point-in-time copy of one disk; *incremental* snapshots store only changes
and are the cheap default. Snapshots are a building block (clone a disk, roll back a risky change), not a backup
strategy — use Azure Backup for retention and application consistency. Generalized (Sysprep) images go into an
Azure Compute Gallery.

**Encryption.** Every managed disk is encrypted at rest by the storage service (SSE) with platform-managed keys, or
with customer-managed keys through a *disk encryption set*. SSE does not cover the temporary disk or the host cache;
**encryption at host** does. Azure Disk Encryption (BitLocker in the guest) is on a retirement path — see
[06-05](../05-hybrid-storage-and-files/README.md) for details and dates.

### 3. Capacity: sizes, resizing and scale sets (3.2.b)

**Reading a size name** — `Standard_D4ads_v5`: family `D` (general purpose), `4` vCPUs, feature letters `a` (AMD),
`d` (local temp disk), `s` (Premium storage capable), version `v5`. Other families: `B` burstable (CPU credits),
`E` memory-optimized, `F` compute-optimized, `L` storage-optimized, `M` very large memory, `N` GPU.
The size sets the vCPU/RAM, maximum data disks, uncached and cached IOPS/throughput, maximum NICs, network bandwidth
and whether accelerated networking is supported.

| Resize rule | Why it matters |
|---|---|
| A resize **always restarts** the VM | Schedule it; warn application owners |
| Only sizes available on the **current hardware cluster** are offered while the VM runs | If the target is missing, deallocate the VM and look again (`Get-AzVMSize -ResourceGroupName … -VMName …`) |
| VMs in an **availability set** share hardware clusters | A size missing from the cluster may require deallocating **all** VMs in the set |
| Windows VMs cannot move directly between a size **with** a temp disk and a size **without** one (either direction) | Deploy a new VM from a snapshot of the OS disk instead; move `pagefile.sys` to `C:` first |
| The target must support the VM's **generation**, **security type** (Trusted Launch), disk count, NIC count, Premium storage and accelerated networking | Otherwise the resize is rejected |
| Regional **vCPU quota** per family and in total | `Get-AzVMUsage -Location <region>`; request an increase if exceeded |

**VM Scale Sets.** A scale set manages a group of VMs as one capacity pool.

| | Flexible orchestration (recommended for new deployments) | Uniform orchestration |
|---|---|---|
| Instances | Ordinary `Microsoft.Compute/virtualMachines` resources you can manage individually | Identical instances of one model (`virtualMachineScaleSets/virtualMachines`) |
| Placement | Spreads across zones and fault domains | Spreads across zones / placement groups |
| Mixed sizes, attach existing VMs | Possible (with restrictions) | No |
| Default outbound Internet access | **None** — give the subnet a NAT gateway or a load balancer outbound rule | Legacy default outbound possible |

**Autoscale** (Azure Monitor) changes the instance count between a *minimum*, *maximum* and *default*, based on
metric rules (for example `Percentage CPU` average > 70 % for 10 minutes → +1; < 30 % → −1), schedules or
predictive profiles. A **cool-down** prevents flapping; **scale-in policy** (Default, NewestVM, OldestVM) and
**instance protection** decide which VMs are removed. Pair scale sets with a health probe or the Application
Health extension and **automatic repairs**.

### 4. Availability sets and zones (3.2.c)

| | Availability set | Availability zones |
|---|---|---|
| Protects against | Rack/power/switch failure (**fault domain**) and Azure planned maintenance (**update domain**) inside one datacenter | Loss of a whole datacenter in the region |
| Configuration | FD count (up to 3, region-dependent; often 2) and UD count (default 5, up to 20) — fixed at creation; *Aligned* SKU for managed disks | Zone `1`, `2` or `3` chosen per VM at creation |
| Joining later | **Not possible** — a VM is placed in a set only at creation; recreate it from its disks | Changing zone also means recreation (or zone-move tooling where offered) |
| Dependencies | Basic/Standard LB | **Standard** public IP and **Standard** LB (zone-redundant), ZRS or zonal disks |
| Typical VM connectivity SLA | 99.95 % for two or more VMs in the set | 99.99 % for two or more VMs across two or more zones |

A VM is in an availability set **or** a zone, never both. The single-instance SLA depends on the disk types
(Premium/Ultra highest, Standard HDD lowest) — check the current Microsoft SLA document before quoting numbers.
Proximity placement groups do the opposite (keep VMs close for latency), so balance the two goals.

```mermaid
flowchart TB
    subgraph AS["Availability set avset-app (FD 2, UD 5)"]
        FD0["Fault domain 0<br/>vm-app01 (UD 0)"]
        FD1["Fault domain 1<br/>vm-app02 (UD 1)"]
    end
    subgraph REG["Region with zones"]
        Z1["Zone 1<br/>vm-web01"]
        Z2["Zone 2<br/>vm-web02"]
        Z3["Zone 3<br/>(spare capacity)"]
    end
```

### 5. Secure administrative access: Azure Bastion and JIT (3.2.d)

**Azure Bastion** is a managed jump service inside the VNet. The administrator connects over **TLS 443** (browser or
native client) and Bastion opens RDP/SSH to the VM's **private** IP, so the VM needs no public IP and no inbound
rule from the Internet.

| Capability | Developer | Basic | Standard | Premium |
|---|---|---|---|---|
| Dedicated deployment / `AzureBastionSubnet` (/26 or larger) / Standard static public IP | No (shared, free, limited regions, one connection at a time) | Yes | Yes | Yes (public IP optional with private-only deployment) |
| Reach VMs in peered VNets | No | Yes | Yes | Yes |
| Native client (`az network bastion rdp/ssh`), IP-based connection, custom ports, shareable link, file transfer | No | No | Yes | Yes |
| Host scaling (instances) | — | 2 fixed | 2–50 | 2–50 |
| Session recording | No | No | No | Yes |

Upgrading a SKU is supported; downgrading is not (delete and redeploy). If you attach an NSG to
`AzureBastionSubnet` it must allow the documented control-plane and data-plane flows (443 inbound from `Internet`
and `GatewayManager`, 443 from `AzureLoadBalancer`, RDP/SSH outbound to `VirtualNetwork`, 443 outbound to
`AzureCloud`, plus Bastion's internal data-plane ports).

**Just-in-time VM access** is a Microsoft Defender for Cloud feature that requires **Defender for Servers Plan 2**.
Enabling JIT adds *deny* rules for the chosen ports (for example 3389) to the VM's NSG (and Azure Firewall rules if
one protects the VM). A user with the right RBAC permission *requests* access for a source IP and a duration;
Defender temporarily inserts an *allow* rule with a higher priority, then restores the NSG when the window ends
(existing sessions are not cut). Requests are recorded in the Activity Log. Points to remember:

- Pre-existing NSG rules for the same port keep their priority — an old "allow 3389 from Any" defeats JIT.
- The VM needs an NSG on its NIC or subnet (or a supported Azure Firewall); otherwise it is listed as *Unsupported*.
- A custom role with `Microsoft.Security/locations/jitNetworkAccessPolicies/initiate/action` lets helpdesk staff request access without being able to edit the NSG.
- Bastion removes the public exposure entirely; JIT shortens it. Many designs use Bastion everywhere and keep JIT for exceptional direct access.

```mermaid
sequenceDiagram
    participant A as Admin (203.0.113.50)
    participant D as Defender for Cloud (JIT)
    participant N as NSG nsg-vm-ws02
    participant V as vm-ws02
    A->>D: Request 3389 for 1 h from 203.0.113.50
    D->>D: RBAC check (initiate action)
    D->>N: Insert allow 3389 from 203.0.113.50 (priority above deny)
    A->>V: RDP session
    D->>N: After 1 h restore deny rule
```

### 6. VM network configuration (3.2.e)

- **Subnets** lose five addresses each (network, `.1` gateway, `.2`/`.3` Azure DNS mapping, broadcast); the smallest IPv4 subnet is /29.
- **NIC IP configuration**: private IP *Dynamic* or *Static* — both are delivered by Azure DHCP. Keep Windows on DHCP; a manually typed static IP inside the guest is the classic way to lose a VM.
- **Secondary NICs** (count limited by size) must be in the same VNet; adding or removing a NIC requires the VM to be **deallocated**; only the primary NIC gets a default gateway, so add routes inside Windows for other subnets if needed.
- **Public IP**: Standard SKU, static, closed until an NSG allows traffic. Basic public IPs are retired.
- **NSGs** on subnet and/or NIC; inbound evaluated subnet → NIC, outbound NIC → subnet; priorities 100–4096, lowest number wins, first match stops; default rules (65000+) allow VNet and load balancer traffic and deny the rest inbound. **Application security groups** let rules target roles (`asg-web`) instead of IPs.
- **Accelerated networking** (SR-IOV) bypasses the host virtual switch for lower latency and CPU; supported on most sizes with 2+ vCPUs; enable at creation or while the VM is deallocated.
- **DNS servers** can be set per VNet or per NIC (NIC wins). Azure-provided DNS is 168.63.129.16. A VM picks up a DNS change after restart or DHCP renewal.
- **IP forwarding** on the NIC is required when the VM routes traffic it does not own (RRAS, NVA), together with routing inside Windows.
- **Outbound access**: subnets of new VNets created with current API versions are *private* by default (no implicit Internet egress), and VMSS Flexible never had default outbound access. Windows activation and Windows Update need an explicit method: NAT gateway (recommended), load balancer outbound rules, an instance public IP, or a firewall/NVA through a UDR. Labs in this module set `defaultOutboundAccess: true` on the lab subnet to stay cheap and say so; do not copy that into production.

### 7. Operating and repairing VMs without RDP

| Tool | What it gives you | Prerequisite |
|---|---|---|
| **Boot diagnostics** | Screenshot and serial log of the boot | Enabled on the VM (managed storage account is fine) |
| **Serial console** | Text console to the VM's COM1 → Windows **Special Administration Console (SAC)** → `cmd` channel | Boot diagnostics; a local account with password; RBAC *Virtual Machine Contributor* or higher |
| **Run Command** (`Invoke-AzVMRunCommand`) | Runs a PowerShell script as SYSTEM through the VM agent | Running VM agent; outbound to 168.63.129.16 |
| **Reset password / Reset configuration** (VMAccess extension) | New local admin password; resets RDP service settings and firewall rule | VM agent |
| **Redeploy** | Moves the VM to a new host (temp disk is lost) | — |
| **Network Watcher** | IP flow verify, effective security rules, next hop, connection troubleshoot | Network Watcher enabled in the region |

## Configuration Reference

```powershell
# Sign in and target a subscription (interactive; no secrets in scripts)
Connect-AzAccount
Set-AzContext -Subscription '<subscription name or id>'

# Resource group with tags
New-AzResourceGroup -Name rg-lab-0603-01 -Location westeurope -Tag @{ lab = 'win-lab-06-03-01'; owner = 'learner' }

# Attach a new 32 GiB Standard SSD data disk on LUN 1 with ReadOnly caching
$vm   = Get-AzVM -ResourceGroupName rg-lab-0603-01 -Name vm-ws01
$cfg  = New-AzDiskConfig -Location $vm.Location -CreateOption Empty -DiskSizeGB 32 -SkuName StandardSSD_LRS
$disk = New-AzDisk -ResourceGroupName rg-lab-0603-01 -DiskName datadisk-vm-ws01-01 -Disk $cfg
$vm   = Add-AzVMDataDisk -VM $vm -Name $disk.Name -ManagedDiskId $disk.Id -Lun 1 -CreateOption Attach -Caching ReadOnly
Update-AzVM -ResourceGroupName rg-lab-0603-01 -VM $vm

# Expand a data disk online, then extend the volume in the guest
New-AzDiskUpdateConfig -DiskSizeGB 64 | Update-AzDisk -ResourceGroupName rg-lab-0603-01 -DiskName datadisk-vm-ws01-01

# Incremental snapshot before a risky change
$snap = New-AzSnapshotConfig -SourceUri $disk.Id -Location $vm.Location -CreateOption Copy -Incremental
New-AzSnapshot -ResourceGroupName rg-lab-0603-01 -SnapshotName snap-data01-before -Snapshot $snap

# Resize
Get-AzVMSize -ResourceGroupName rg-lab-0603-01 -VMName vm-ws01 | Select-Object Name, NumberOfCores, MemoryInMB
$vm.HardwareProfile.VmSize = 'Standard_D2s_v5'
Update-AzVM -ResourceGroupName rg-lab-0603-01 -VM $vm
Get-AzVMUsage -Location westeurope | Where-Object { $_.Name.LocalizedValue -match 'Total Regional vCPUs|DSv5' }

# Static private IP on the NIC (never inside Windows)
$nic = Get-AzNetworkInterface -ResourceGroupName rg-lab-0603-01 -Name nic-vm-ws01
$nic.IpConfigurations[0].PrivateIpAllocationMethod = 'Static'
$nic.IpConfigurations[0].PrivateIpAddress = '10.20.1.10'
Set-AzNetworkInterface -NetworkInterface $nic

# Run a script in the guest without RDP
Invoke-AzVMRunCommand -ResourceGroupName rg-lab-0603-01 -VMName vm-ws01 -CommandId RunPowerShellScript `
    -ScriptString 'Get-Disk | Format-Table Number, PartitionStyle, Size, OperationalStatus'
```

```bash
# Azure CLI equivalents
az vm list-vm-resize-options -g rg-lab-0603-01 -n vm-ws01 -o table
az vm resize -g rg-lab-0603-01 -n vm-ws01 --size Standard_D2s_v5
az vm disk attach -g rg-lab-0603-01 --vm-name vm-ws01 --name datadisk-vm-ws01-02 --new --size-gb 32 --sku StandardSSD_LRS --lun 2
az network bastion rdp -n bas-lab -g rg-lab-0603-04 --target-resource-id "$(az vm show -g rg-lab-0603-04 -n vm-ws04 --query id -o tsv)"
az vmss create -g rg-lab-0603-03 -n vmss-web --orchestration-mode Flexible --image Win2022Datacenter \
  --vm-sku Standard_B2s_v2 --instance-count 2 --zones 1 2 3 --admin-username labadmin
```

## Verification Commands

| Command | Look for |
|---|---|
| `Get-AzVM -ResourceGroupName <rg> -Name <vm> -Status` | `PowerState/running` vs `deallocated`, `PlatformFaultDomain`, `PlatformUpdateDomain` |
| `(Get-AzVM …).StorageProfile.DataDisks \| ft Lun, Name, Caching, DiskSizeGB` | LUNs, caching per disk |
| `Get-AzDisk -ResourceGroupName <rg> \| ft Name, Sku, DiskSizeGB, DiskState, Zones` | `Attached`/`Unattached` (orphans), SKU, zone |
| `Get-AzVMSize -ResourceGroupName <rg> -VMName <vm>` | Sizes available on the current cluster |
| `Get-AzVmss`, `Get-AzVM -ResourceGroupName <rg> \| ft Name, Zones` | Scale-set instances and their zones |
| `Get-AzEffectiveNetworkSecurityGroup -NetworkInterfaceName <nic> -ResourceGroupName <rg>` | Merged subnet + NIC rules |
| `Get-AzEffectiveRouteTable -NetworkInterfaceName <nic> -ResourceGroupName <rg>` | System routes, UDRs, gateway routes |
| `Get-AzJitNetworkAccessPolicy` | Ports, maximum duration, last requests |
| `Get-AzBastion -ResourceGroupName <rg>` | SKU, `EnableTunneling` (native client), scale units |
| In the guest: `Get-Disk`, `Get-Volume`, `Get-NetIPConfiguration`, `Get-Service WindowsAzureGuestAgent, RdAgent` | Disk initialization, DHCP-assigned IP and DNS, agent health |

## Troubleshooting

| Symptom | Likely cause | Diagnose / fix |
|---|---|---|
| New data disk not visible as a drive | Disk attached but RAW (not initialized) | `Get-Disk \| Where PartitionStyle -eq RAW` → `Initialize-Disk`, `New-Partition`, `Format-Volume` |
| Expanded disk still shows old size in Windows | Partition not extended | `Update-Disk`, `Resize-Partition -Size (Get-PartitionSupportedSize …).SizeMax` |
| "The requested size is not available in the current hardware cluster" | Target size not on cluster | Deallocate (all VMs in the availability set if needed) and resize |
| Resize rejected between `D2ds_v5` and `D2s_v5` | Temp-disk ↔ no-temp-disk change on Windows | New VM from OS-disk snapshot; move pagefile first |
| Deployment fails *QuotaExceeded* | Regional or family vCPU quota | `Get-AzVMUsage`; request quota increase or smaller size |
| Cannot add an existing VM to an availability set | Placement is creation-time only | Recreate the VM from its disks into the set |
| RDP through JIT still open from anywhere | Old allow rule with higher priority | Effective security rules; delete the legacy rule |
| Bastion deployment fails | Subnet not named `AzureBastionSubnet`, smaller than /26, or wrong public IP SKU | Fix subnet/IP; for Developer SKU no subnet is needed |
| VM unreachable after someone set a static IP in Windows | Guest IP differs from NIC IP | Serial console / Run Command: `Set-NetIPInterface -Dhcp Enabled`; or *Reset configuration* |
| Windows activation fails on a new VNet | No outbound path (private subnet) | Add NAT gateway or explicit outbound; check route to `azkms.core.windows.net` |
| Run Command / extensions time out | VM agent stopped or 168.63.129.16 blocked | Serial console: `sc query WindowsAzureGuestAgent`; firewall rules |

## Knowledge Check

**Q1.** You attach a 64 GiB data disk to a Windows Server VM, but File Explorer shows nothing new. What is missing?

<details><summary>Answer</summary>

The disk is RAW. Initialize it (GPT), create a partition and format it inside Windows; Azure only presents the block device on a LUN.

</details>

**Q2.** Which disk caching setting do you use for the disk holding NTDS.dit and SYSVOL on a domain controller VM, and why?

<details><summary>Answer</summary>

None. AD DS relies on write-through to stable storage; host write caching could acknowledge writes that are not yet persisted.

</details>

**Q3.** A running VM must go from `Standard_B2s_v2` to `Standard_E4s_v5`, but the size is not in the list. What do you do?

<details><summary>Answer</summary>

Deallocate the VM so that all sizes in the region are offered (the running VM only sees sizes on its current hardware cluster), check quota, then resize. In an availability set you may have to deallocate every VM in the set.

</details>

**Q4.** Why can a Windows VM on `Standard_D2ds_v5` not simply be resized to `Standard_D2s_v5`?

<details><summary>Answer</summary>

The first size has a local temporary disk and the second does not; Azure blocks that transition for Windows VMs. Create a new VM from a snapshot of the OS disk (after moving the page file to C:).

</details>

**Q5.** A company wants 99.99 % VM connectivity SLA for two web servers. Availability set or zones?

<details><summary>Answer</summary>

Availability zones — two or more VMs across at least two zones. Two VMs in one availability set give the lower (99.95 %) tier. Zone placement also requires Standard public IPs and load balancers.

</details>

**Q6.** What is the smallest subnet for a Basic or Standard Azure Bastion, and what must it be called?

<details><summary>Answer</summary>

/26 or larger, named exactly `AzureBastionSubnet`. The Developer SKU needs no dedicated subnet.

</details>

**Q7.** JIT is enabled for port 3389, yet RDP from any Internet address still works. Why?

<details><summary>Answer</summary>

A pre-existing NSG rule allowing 3389 has a higher priority (lower number) than JIT's deny rule. JIT does not remove existing rules; delete or tighten the legacy rule.

</details>

**Q8.** Which Bastion SKU do you need to RDP with `mstsc` through `az network bastion rdp` and to upload files?

<details><summary>Answer</summary>

Standard (or Premium), with native client support (`EnableTunneling`) turned on.

</details>

**Q9.** You add a second NIC to a running VM and the operation fails. Why?

<details><summary>Answer</summary>

NICs can be added or removed only while the VM is stopped (deallocated). The size must also allow the NIC count.

</details>

**Q10.** A new VMSS in Flexible mode cannot activate Windows or reach Windows Update. What is the cause?

<details><summary>Answer</summary>

Flexible scale-set instances have no default outbound access. Give the subnet an explicit outbound method — typically a NAT gateway — or a load balancer with outbound rules.

</details>

## Labs

| Lab | Level | Objectives | Purpose |
|---|---|---|---|
| [win-lab-06-03-01-azure-vm-disks-network-basics](labs/win-lab-06-03-01-azure-vm-disks-network-basics/README.md) | Fundamentals | 3.2.a, 3.2.b, 3.2.e | Bicep-deployed Windows Server VM: static private IP, NSG, data disk initialization and online expansion, snapshot, resize, Run Command |
| [win-lab-06-03-02-azure-availability-bastion-jit](labs/win-lab-06-03-02-azure-availability-bastion-jit/README.md) | Fundamentals | 3.2.c, 3.2.d | Availability set vs zonal VMs, fault/update domains, Bastion Developer, JIT policy and request |
| [win-lab-06-03-03-azure-vmss-flex-disk-performance](labs/win-lab-06-03-03-azure-vmss-flex-disk-performance/README.md) | Intermediate | 3.2.a, 3.2.b, 3.2.c | Zone-spread VMSS Flexible with NAT gateway and autoscale, disk SKU conversion, caching change, OS-disk expansion, storage pool striping |
| [win-lab-06-03-04-azure-vm-network-secure-access](labs/win-lab-06-03-04-azure-vm-network-secure-access/README.md) | Intermediate | 3.2.d, 3.2.e | Second NIC, ASGs, accelerated networking, NIC DNS, Bastion Standard native client and file transfer, JIT custom role |
| [win-lab-06-03-05-azure-vm-recovery-fault-hunt](labs/win-lab-06-03-05-azure-vm-recovery-fault-hunt/README.md) | Advanced | 3.2.a–3.2.e | Six injected faults: guest static IP, blocked agent, RAW disk, temp-disk resize trap, JIT bypass rule, Bastion subnet — repaired with serial console, Run Command and Network Watcher |

### References

- Microsoft Learn — Azure managed disks overview: <https://learn.microsoft.com/azure/virtual-machines/managed-disks-overview>
- Microsoft Learn — Expand virtual hard disks on a Windows VM: <https://learn.microsoft.com/azure/virtual-machines/windows/expand-os-disk>
- Microsoft Learn — Resize a virtual machine: <https://learn.microsoft.com/azure/virtual-machines/resize-vm>
- Microsoft Learn — Virtual Machine Scale Sets orchestration modes: <https://learn.microsoft.com/azure/virtual-machine-scale-sets/virtual-machine-scale-sets-orchestration-modes>
- Microsoft Learn — Availability options for Azure VMs: <https://learn.microsoft.com/azure/virtual-machines/availability>
- Microsoft Learn — Azure Bastion SKU comparison: <https://learn.microsoft.com/azure/bastion/configuration-settings>
- Microsoft Learn — Just-in-time VM access: <https://learn.microsoft.com/azure/defender-for-cloud/just-in-time-access-usage>
- Microsoft Learn — Default outbound access: <https://learn.microsoft.com/azure/virtual-network/ip-services/default-outbound-access>
- Microsoft Learn — Azure serial console for Windows: <https://learn.microsoft.com/troubleshoot/azure/virtual-machines/windows/serial-console-windows>

## ملخص بالعربية

جهاز Windows Server في Azure هو نفسه نظام Windows Server، لكن العتاد الافتراضي أصبح موارد مستقلة في Azure: **قرص النظام** و**أقراص البيانات** (Managed disks على أرقام LUN) و**القرص المؤقت** غير الدائم، وبطاقة الشبكة (NIC) والعنوان العام. نختار نوع القرص (Standard HDD أو Standard SSD أو Premium SSD أو Premium SSD v2 أو Ultra) والتخزين المؤقت (ReadWrite أو ReadOnly أو None، و None لقاعدة بيانات AD)، ونكبّر الأقراص ولا نصغّرها، ثم نمدد القسم داخل Windows. **تغيير الحجم** يعيد تشغيل الجهاز دائماً، وإذا لم يظهر الحجم المطلوب نوقف الجهاز مع تحرير الموارد (Deallocate)، ولا يُسمح لأجهزة Windows بالانتقال المباشر بين حجم فيه قرص مؤقت وحجم بلا قرص مؤقت. **VMSS** بوضع Flexible مع **Autoscale** يوسّع السعة أفقياً. **مجموعة الإتاحة** توزع الأجهزة على Fault domains وUpdate domains داخل مركز بيانات واحد، و**مناطق الإتاحة** تحمي من فقدان مركز بيانات كامل، ولا يجتمعان، ولا يُضاف جهاز قائم إلى مجموعة إتاحة. للوصول الإداري الآمن نستخدم **Azure Bastion** (عبر TLS 443 إلى العنوان الخاص، و`AzureBastionSubnet` بحجم /26 أو أكبر لفئات Basic وما فوق) و**JIT** في Defender for Cloud الذي يفتح Port الإدارة مؤقتاً لعنوان محدد. وفي الشبكة نضبط العنوان الثابت على بطاقة Azure لا داخل Windows، ونستخدم NSG وASG والشبكة المسرّعة وDNS على مستوى الشبكة أو البطاقة، ونوفر طريقاً صريحاً للخروج إلى الإنترنت. وللإصلاح دون RDP نستخدم Boot diagnostics وSerial console وRun Command وNetwork Watcher.
