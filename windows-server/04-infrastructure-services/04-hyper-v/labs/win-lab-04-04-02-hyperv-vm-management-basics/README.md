# Lab 04-04-02 — Hyper-V Fundamentals: Switches, VHDX, Memory, Integration Services and Checkpoints

| Item | Value |
|---|---|
| Lab ID | `win-lab-04-04-02-hyperv-vm-management-basics` |
| Track / Module | Windows Server — [04-04 Hyper-V](../../README.md) |
| Level | Fundamentals (lab.yaml `level: fundamentals`) — first of three labs in this module |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V (outer host), VMware Workstation with "Virtualize Intel VT-x/EPT" as an alternative outer host |
| Requirements | Windows Server 2022/2025 evaluation (free); Ubuntu Server 24.04 LTS (free); physical host with VT-x/AMD-V and 16+ GB RAM; **nested virtualization**; not CML-Free compatible (Windows images) |
| Exam mapping | Modern: AZ-802 3.1.a Enhanced Session, 3.1.b PowerShell Direct/SSH Direct, 3.1.c nested virtualization, 3.1.d memory, 3.1.e integration services, 3.1.h checkpoints, 3.1.j virtual hard disks, 3.1.m virtual switch — confirm on learn.microsoft.com; Legacy: MCSA 70-740 "Implement Hyper-V" |
| Scope | Modern — Windows Server 2022/2025 |
| Validation status | Static review — not executed on an emulator |

## 1. Objective

- Enable nested virtualization for a Hyper-V host VM and install the Hyper-V role inside it.
- Create and compare External, Internal and Private virtual switches.
- Build generation 2 VMs from a sysprepped parent VHDX with differencing disks; convert, resize and inspect VHDX files.
- Configure dynamic memory (startup, minimum, maximum, buffer, weight) and observe memory demand.
- Configure integration services (Guest Service Interface, Time Synchronization) and copy a file into a VM without networking.
- Use Enhanced Session Mode, PowerShell Direct and (optional) SSH Direct to a Linux guest.
- Compare production and standard checkpoints, apply and delete them, and export/import a VM as a copy.

## 2. Scenario

Corp Example's developers ask for "throw-away" Windows and Linux test servers. The infrastructure team
gets one physical lab host and decides to run a dedicated Hyper-V host (HV01) as a VM so the setup can
be checkpointed and rebuilt. VMs must be created quickly from one golden image, use memory
efficiently, and be manageable even when their network is misconfigured. The advanced lab of this
module ([04-04](../win-lab-04-04-hyperv-vswitch-replica/README.md)) later adds a second host, live
migration and Hyper-V Replica.

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| LABHOST | Physical outer host, private switch `LAB-SW` | Windows Server 2025 / Windows 11 Pro, VT-x/AMD-V with SLAT | 4+ cores / 16+ GB | 1 |
| HV01 | Nested Hyper-V host | Windows Server 2022/2025 (evaluation) | 4 / 8 GB **static** | 1 |
| VM-APP01 | Windows guest (differencing disk) | Windows Server 2022/2025, generation 2, sysprepped parent `WS2022-Parent.vhdx` | 2 / 1–4 GB dynamic | 1 |
| VM-LNX01 | Linux guest | Ubuntu Server 24.04 LTS, generation 2 (Secure Boot template *Microsoft UEFI Certificate Authority*) | 1 / 1 GB | 1 |
| LAB-SW | Private switch on LABHOST, access VLAN 100 | Hyper-V private virtual switch | — | 1 |

Five nodes. HV01 needs 60 GB for `D:\Hyper-V` plus the parent VHDX. Create the parent once with Sysprep
(`sysprep /generalize /oobe /shutdown`) in any generation 2 VM, then copy its VHDX to `D:\Hyper-V\VHDs\WS2022-Parent.vhdx` on HV01.
**Nested virtualization requirements:** Intel VT-x with EPT or AMD-V with RVI on LABHOST; HV01 must be off when
virtualization extensions are exposed; dynamic memory is not supported for a VM that runs Hyper-V; MAC address
spoofing is required for guests to reach the network through HV01's external switch.

## 4. Topology

```mermaid
flowchart TB
    subgraph LABHOST["LABHOST — private switch LAB-SW (VLAN 100)"]
        subgraph HV01["HV01 — nested Hyper-V (ExposeVirtualizationExtensions, MAC spoofing)"]
            EXT["LAB-EXT (External)<br/>vEthernet 10.0.100.61/24"]
            INT["LAB-INT (Internal)<br/>vEthernet 10.0.150.1/24"]
            PRIV["LAB-PRIV (Private)<br/>no host vNIC"]
            APP["VM-APP01 gen 2<br/>10.0.150.11<br/>differencing VHDX"]
            LNX["VM-LNX01 gen 2 Ubuntu<br/>10.0.150.21"]
        end
    end
    APP --- INT
    LNX --- INT
    EXT --- |"LAB-SW access VLAN 100<br/>10.0.100.0/24"| LABHOST
```

## 5. IP Addressing Table

| Device | Interface | Switch | IPv4 | Gateway |
|---|---|---|---|---|
| HV01 | vEthernet (LAB-EXT) | LAB-EXT | 10.0.100.61/24 | 10.0.100.1 (optional) |
| HV01 | vEthernet (LAB-INT) | LAB-INT | 10.0.150.1/24 | — |
| VM-APP01 | Ethernet | LAB-INT | 10.0.150.11/24 | 10.0.150.1 (no routing configured; host reachability only) |
| VM-LNX01 | eth0 | LAB-INT | 10.0.150.21/24 | 10.0.150.1 |
| (test) VM-APP01-COPY | Ethernet | LAB-PRIV | 10.0.151.11/24 | — |

## 6. VLAN Table

| Level | Switch | Mode | VLAN | Purpose |
|---|---|---|---|---|
| LABHOST | `LAB-SW` → HV01 | Access | 100 | HV01 management (external switch uplink) |
| HV01 | `LAB-EXT` | Untagged | — | Shares HV01's NIC with the management OS |
| HV01 | `LAB-INT` | Untagged | — | 10.0.150.0/24, host + VMs |
| HV01 | `LAB-PRIV` | Untagged | — | 10.0.151.0/24, VMs only, isolated from the host |

No 802.1Q tagging inside HV01 in this lab; VLAN trunks and SET are introduced in [Lab 04-04-03](../win-lab-04-04-03-hyperv-set-teaming-and-qos/README.md).

## 7. Configuration Files

| Script | Run on | Purpose |
|---|---|---|
| [scripts/Set-LabHyperVHostBasics.ps1](scripts/Set-LabHyperVHostBasics.ps1) | HV01 | Hyper-V role, default paths, Enhanced Session policy, External/Internal/Private switches |
| [scripts/New-LabDifferencingVM.ps1](scripts/New-LabDifferencingVM.ps1) | HV01 | Read-only parent, differencing disks, gen 2 VMs, dynamic memory, production checkpoints, integration services |
| [scripts/Remove-LabHyperVBasics.ps1](scripts/Remove-LabHyperVBasics.ps1) | HV01 | Cleanup (section 14) |

## 8. Implementation Steps

**Task 1 — Nested virtualization (LABHOST).** With HV01 **off**:

```powershell
Set-VMProcessor -VMName HV01 -ExposeVirtualizationExtensions $true -Count 4
Set-VMMemory -VMName HV01 -DynamicMemoryEnabled $false -StartupBytes 8GB
Get-VMNetworkAdapter -VMName HV01 | Set-VMNetworkAdapter -MacAddressSpoofing On
Set-VMNetworkAdapterVlan -VMName HV01 -Access -VlanId 100
Checkpoint-VM -Name HV01 -SnapshotName Baseline
Start-VM HV01
```

**Task 2 — Role and switches (HV01, from the VM console).**

```powershell
.\Set-LabHyperVHostBasics.ps1 -PhysicalAdapter Ethernet -VmRoot D:\Hyper-V -WhatIf
.\Set-LabHyperVHostBasics.ps1 -PhysicalAdapter Ethernet -VmRoot D:\Hyper-V     # installs Hyper-V, restarts
.\Set-LabHyperVHostBasics.ps1 -PhysicalAdapter Ethernet -VmRoot D:\Hyper-V     # switches, paths, Enhanced Session
```

Then set 10.0.100.61/24 on `vEthernet (LAB-EXT)` if DHCP is not used. Note which switch types create a host vNIC: External (with `-AllowManagementOS`) and Internal do; Private does not.

**Task 3 — Virtual hard disks.** Inspect the parent, then build the VM on a differencing disk:

```powershell
Get-VHD D:\Hyper-V\VHDs\WS2022-Parent.vhdx | Format-List VhdFormat, VhdType, Size, FileSize
.\New-LabDifferencingVM.ps1 -Name VM-APP01 -ParentVhd D:\Hyper-V\VHDs\WS2022-Parent.vhdx -WhatIf
.\New-LabDifferencingVM.ps1 -Name VM-APP01 -ParentVhd D:\Hyper-V\VHDs\WS2022-Parent.vhdx
Get-VHD D:\Hyper-V\VHDs\VM-APP01.vhdx | Format-List VhdType, ParentPath, FileSize
```

Also practise the other disk operations on a scratch disk:

```powershell
New-VHD -Path D:\Hyper-V\VHDs\Data01.vhdx -SizeBytes 10GB -Dynamic
Resize-VHD -Path D:\Hyper-V\VHDs\Data01.vhdx -SizeBytes 20GB             # grow (shrink only to the minimum size)
Convert-VHD -Path D:\Hyper-V\VHDs\Data01.vhdx -DestinationPath D:\Hyper-V\VHDs\Data01-fixed.vhdx -VHDType Fixed
Add-VMHardDiskDrive -VMName VM-APP01 -Path D:\Hyper-V\VHDs\Data01-fixed.vhdx      # SCSI hot-add works while running
```

**Task 4 — Linux guest.** Create VM-LNX01 (gen 2) on LAB-INT from the Ubuntu ISO and switch Secure Boot to the Linux template:

```powershell
New-VM -Name VM-LNX01 -Generation 2 -MemoryStartupBytes 1GB -NewVHDPath D:\Hyper-V\VHDs\VM-LNX01.vhdx -NewVHDSizeBytes 20GB -SwitchName LAB-INT
Set-VMFirmware -VMName VM-LNX01 -SecureBootTemplate MicrosoftUEFICertificateAuthority
Add-VMDvdDrive -VMName VM-LNX01 -Path D:\ISO\ubuntu-24.04-live-server-amd64.iso
```

Install Ubuntu with OpenSSH, then set 10.0.150.21/24 (netplan). Ubuntu kernels include the Hyper-V integration drivers (`lsmod | grep hv_`).

**Task 5 — Memory.** Start VM-APP01, complete OOBE, set 10.0.150.11/24. Watch memory with
`Get-VM VM-APP01 | Format-List MemoryAssigned, MemoryDemand, MemoryStatus` while running a memory-hungry task in the guest. Change the
minimum while the VM runs (`Set-VMMemory VM-APP01 -MinimumBytes 768MB` is allowed online; startup memory and enabling/disabling dynamic memory need the VM off).

**Task 6 — Integration services and Enhanced Session.**

```powershell
Get-VMIntegrationService -VMName VM-APP01 | Format-Table Name, Enabled, PrimaryStatusDescription
Copy-VMFile -Name VM-APP01 -SourcePath C:\Temp\tools.zip -DestinationPath C:\Temp\tools.zip -CreateFullPath -FileSource Host
```

`Copy-VMFile` needs *Guest Service Interface* (enabled by the script). Connect with `vmconnect.exe localhost VM-APP01` and select
*Enhanced session* (clipboard, drive and audio redirection over VMBus; requires the host policy set in Task 2 and an RDP-capable Windows guest).

**Task 7 — PowerShell Direct and SSH Direct.** On HV01 disconnect VM-APP01's NIC (`Disconnect-VMNetworkAdapter -VMName VM-APP01`) and manage it anyway:

```powershell
$cred = Get-Credential -UserName 'VM-APP01\Administrator' -Message 'Guest local administrator'
Invoke-Command -VMName VM-APP01 -Credential $cred -ScriptBlock { Get-NetIPAddress -AddressFamily IPv4 | Select-Object InterfaceAlias, IPAddress }
Enter-PSSession -VMName VM-APP01 -Credential $cred
```

PowerShell Direct works only from the Hyper-V host, only to running Windows guests, and needs guest credentials. Reconnect the NIC with
`Connect-VMNetworkAdapter -VMName VM-APP01 -SwitchName LAB-INT`. *Optional:* SSH Direct to the Linux guest (`hvc ssh <user>@VM-LNX01`)
uses Hyper-V sockets instead of the network; the guest-side requirements depend on the distribution — follow the Microsoft Learn article
"Manage Linux VMs with SSH Direct" rather than guessing.

**Task 8 — Checkpoints.**

```powershell
Checkpoint-VM -Name VM-APP01 -SnapshotName 'Before-Change'          # production (VSS in guest, VM restarts cold on apply)
Set-VM -Name VM-APP01 -CheckpointType Standard
Checkpoint-VM -Name VM-APP01 -SnapshotName 'Standard-WithMemory'    # saves memory state
Get-VMSnapshot -VMName VM-APP01 | Format-Table Name, SnapshotType, CreationTime, ParentSnapshotName
Restore-VMSnapshot -VMName VM-APP01 -Name 'Before-Change' -Confirm:$false
Remove-VMSnapshot -VMName VM-APP01 -Name 'Standard-WithMemory'      # merges the AVHDX in the background
Set-VM -Name VM-APP01 -CheckpointType Production
```

**Task 9 — Export and import as a copy.**

```powershell
Export-VM -Name VM-APP01 -Path D:\Exports
$cfg = Get-ChildItem D:\Exports\VM-APP01\'Virtual Machines' -Filter *.vmcx | Select-Object -First 1
$copy = Import-VM -Path $cfg.FullName -Copy -GenerateNewId -VirtualMachinePath D:\Hyper-V\VMs\Copy -VhdDestinationPath D:\Hyper-V\VHDs\Copy
Rename-VM -VM $copy -NewName VM-APP01-COPY
Connect-VMNetworkAdapter -VMName VM-APP01-COPY -SwitchName LAB-PRIV     # isolate the duplicate (same SID/name inside)
```

## 9. Verification

| Check | Command | Expected |
|---|---|---|
| Nested | `Get-VMProcessor -VMName HV01 \| fl ExposeVirtualizationExtensions` (LABHOST) | True |
| Switches | `Get-VMSwitch \| ft Name, SwitchType, AllowManagementOS` (HV01) | LAB-EXT External/True, LAB-INT Internal, LAB-PRIV Private |
| Differencing | `Get-VHD D:\Hyper-V\VHDs\VM-APP01.vhdx \| fl VhdType, ParentPath` | Differencing, parent WS2022-Parent.vhdx |
| Parent protected | `(Get-Item D:\Hyper-V\VHDs\WS2022-Parent.vhdx).IsReadOnly` | True |
| Memory | `Get-VMMemory VM-APP01 \| fl DynamicMemoryEnabled, Minimum, Startup, Maximum, Buffer, Priority` | True, 1 GB, 2 GB, 4 GB, 20, 50 |
| Integration | `Get-VMIntegrationService VM-APP01 -Name 'Guest Service Interface'` | Enabled True, OK |
| Enhanced session | `(Get-VMHost).EnableEnhancedSessionMode` | True |
| PowerShell Direct | `Invoke-Command -VMName VM-APP01 -Credential $cred { hostname }` with NIC disconnected | VM-APP01 |
| Checkpoints | `Get-VM VM-APP01 \| fl CheckpointType, AutomaticCheckpointsEnabled` | Production, False |
| Copy | `Get-VM \| ft Name, Id, State` | VM-APP01-COPY with a different Id |

## 10. Expected Output

Representative output.

```text
PS C:\> Get-VMSwitch | Format-Table Name, SwitchType, AllowManagementOS

Name     SwitchType AllowManagementOS
----     ---------- -----------------
LAB-EXT  External                True
LAB-INT  Internal                True
LAB-PRIV Private                False

PS C:\> Get-VM VM-APP01 | Format-List MemoryAssigned, MemoryDemand, MemoryStatus

MemoryAssigned : 1610612736
MemoryDemand   : 1288490188
MemoryStatus   : OK
```

```text
PS C:\> Get-VMSnapshot -VMName VM-APP01 | Format-Table Name, SnapshotType, ParentSnapshotName

Name                SnapshotType ParentSnapshotName
----                ------------ ------------------
Before-Change       Standard
Standard-WithMemory Standard     Before-Change
```

(`SnapshotType` shows *Standard* for both kinds of user checkpoints; the production/standard difference is whether the guest was quiesced with VSS and whether memory state was saved.)

## 11. Troubleshooting Scenarios

**Fault A — Hyper-V cannot be installed in HV01**

- *Break it:* on LABHOST `Set-VMProcessor -VMName HV01 -ExposeVirtualizationExtensions $false` (VM off), start HV01 and run `Install-WindowsFeature Hyper-V`.
- *Symptoms:* the installation fails with *"Hyper-V cannot be installed: The processor does not have required virtualization capabilities"*; `systeminfo` in HV01 shows *Hyper-V Requirements: Virtualization Enabled In Firmware: No*.
- *Diagnose:* `Get-VMProcessor -VMName HV01 | fl ExposeVirtualizationExtensions`; also check `Get-VMMemory HV01` — dynamic memory must be off.
- *Fix:* stop HV01, `Set-VMProcessor -VMName HV01 -ExposeVirtualizationExtensions $true`, start, install again.

**Fault B — Guests on LAB-EXT have no connectivity (MAC spoofing)**

- *Break it:* connect VM-APP01 to LAB-EXT, then on LABHOST `Set-VMNetworkAdapter -VMName HV01 -MacAddressSpoofing Off`.
- *Symptoms:* HV01 itself still works; VM-APP01 cannot reach 10.0.100.0/24 (ARP replies never arrive).
- *Diagnose:* `Get-VMNetworkAdapter -VMName HV01 | fl MacAddressSpoofing` on LABHOST; `Get-VMNetworkAdapter -VMName VM-APP01 | fl MacAddress` on HV01 (a MAC LABHOST does not know).
- *Fix:* `-MacAddressSpoofing On` on HV01's adapter.

**Fault C — Parent disk modified, child broken**

- *Break it:* remove the read-only flag and mount the parent (`Mount-VHD D:\Hyper-V\VHDs\WS2022-Parent.vhdx`), write a file to it, dismount.
- *Symptoms:* VM-APP01 fails to start: *"The chain of virtual hard disks is broken… The system cannot locate the parent virtual hard disk / IDs do not match"*.
- *Diagnose:* `Test-VHD D:\Hyper-V\VHDs\VM-APP01.vhdx` returns False; `Get-VHD` shows the ParentPath.
- *Fix:* restore the original parent from backup/checkpoint. `Set-VHD -Path <child> -ParentPath <parent> -IgnoreIdMismatch` can relink but risks corruption — acceptable only for a throw-away lab VM. Prevention: keep parents read-only.

**Fault D — Copy-VMFile fails**

- *Break it:* `Disable-VMIntegrationService -VMName VM-APP01 -Name 'Guest Service Interface'`.
- *Symptoms:* `Copy-VMFile` fails with *"Failed to initiate copying files to the guest… The Guest Service Interface is not enabled"* (wording varies).
- *Fix:* `Enable-VMIntegrationService -VMName VM-APP01 -Name 'Guest Service Interface'`.

## 12. Final Solution

- LABHOST: HV01 with exposed virtualization extensions, 8 GB static memory, MAC spoofing, access VLAN 100.
- HV01: Hyper-V role, default paths `D:\Hyper-V\VMs|VHDs`, Enhanced Session policy on, switches LAB-EXT/LAB-INT/LAB-PRIV ([Set-LabHyperVHostBasics.ps1](scripts/Set-LabHyperVHostBasics.ps1)).
- VM-APP01: gen 2, Secure Boot, differencing disk on a read-only parent, dynamic memory 1–4 GB (startup 2 GB, buffer 20 %), production checkpoints without automatic checkpoints, Guest Service Interface on ([New-LabDifferencingVM.ps1](scripts/New-LabDifferencingVM.ps1)); data disk `Data01-fixed.vhdx` on SCSI.
- VM-LNX01: gen 2 Ubuntu with the Microsoft UEFI CA Secure Boot template. VM-APP01-COPY: imported copy with a new ID on LAB-PRIV.

## 13. Lessons Learned

- Nested Hyper-V needs exposed virtualization extensions, static memory and MAC spoofing — miss one and something fails in a different place.
- Switch type decides who can talk: External (VMs + LAN + optionally host), Internal (VMs + host), Private (VMs only).
- Differencing disks save space and time but tie every child to an unchanged parent; never boot or edit the parent.
- Dynamic memory: startup must cover boot, minimum can be changed online, buffer and weight decide who gets memory under pressure.
- PowerShell Direct and Copy-VMFile work through VMBus, so you can fix a VM whose network is broken.
- Production checkpoints are application-consistent change points, not backups; delete them once the change is accepted.

## 14. Cleanup and Reset

1. **Fastest:** shut down HV01 and revert it on LABHOST: `Stop-VM HV01 -Force; Restore-VMCheckpoint -VMName HV01 -Name Baseline -Confirm:$false`.
2. **Script removal (keeps HV01's role):** on HV01 `.\Remove-LabHyperVBasics.ps1 -RemoveSwitches -WhatIf`, then without `-WhatIf` (confirms each deletion).
   The parent VHDX is kept; delete `D:\Hyper-V\VHDs\Data01*.vhdx` and the copy folders under `D:\Hyper-V\*\Copy` if they remain.
3. **Full reset:** on LABHOST `Set-VMProcessor -VMName HV01 -ExposeVirtualizationExtensions $false` (VM off) or delete HV01 with `Remove-VM HV01 -Force` and its VHDX files.
