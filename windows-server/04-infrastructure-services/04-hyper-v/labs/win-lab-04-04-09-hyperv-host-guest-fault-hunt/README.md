# Lab 04-04-09 — Hyper-V Host and Guest Fault Hunt: Enhanced Session, Integration Services, Disk QoS, Teaming and GPU Evidence

| Item | Value |
|---|---|
| Lab ID | `win-lab-04-04-09-hyperv-host-guest-fault-hunt` |
| Track / Module | Windows Server — [04-04 Hyper-V](../../README.md) |
| Level | Advanced (lab.yaml `level: advanced`) — six injected faults plus two evidence tickets, no step-by-step guidance |
| Difficulty | Expert |
| Estimated time | 180 minutes |
| Platforms | Hyper-V (outer host), GNS3 (via tools/gns3_lab.py, bring-your-own Windows image), VMware Workstation with nested VT-x |
| Requirements | Two nested hosts and VM-WEB01 from [lab 04-04-04](../win-lab-04-04-04-hyperv-adapter-teaming-replica-basics/README.md); physical host 32+ GB RAM; not CML-Free compatible |
| Exam mapping | Modern AZ-802 3.1.a, 3.1.e, 3.1.f, 3.1.g, 3.1.j, 3.1.l — confirm on learn.microsoft.com |
| Scope | Modern — Windows Server 2025 Hyper-V |
| Validation status | Static review — not executed by the authors; outputs and evidence are representative |

## 1. Objective

- Isolate host-level versus guest-level causes for access, checkpoint, shutdown, performance and redundancy problems.
- Use host-side evidence (`Get-VMHost`, `Get-VMIntegrationService`, `Get-VMHardDiskDrive`, `Get-VMSwitchTeam`, events) before touching the guest.
- Interpret GPU evidence (DDA and GPU-P) and give a correct fix and runbook.
- Prove every fix against a measurable success criterion.

## 2. Scenario

You inherit the branch Hyper-V pair after a contractor left. The change log is empty. Eight tickets are open.

| # | Ticket |
|---|---|
| T1 | "After VM-WEB01 was moved to HV02, I can't copy files into it through the console any more. On HV01 it worked." |
| T2 | "Nightly checkpoint before patching fails for VM-WEB01." |
| T3 | "During host maintenance VM-WEB01 is powered off hard instead of shutting down." |
| T4 | "The web app is unbearably slow when writing logs." |
| T5 | "Monitoring says VM-WEB01's team is degraded." |
| T6 | "Monitoring says HV01's uplink has no redundancy." |
| T7 | "The render VM on HVGPU01 shows its GPU with an error after a BIOS update." (evidence E7) |
| T8 | "VDI01 won't live-migrate from HVGPU01 to HVGPU03." (evidence E8) |

## 3. Required Devices

| Device | Role | Image | vCPU / RAM | Qty |
|---|---|---|---|---|
| LABHOST | Outer host | Windows Server 2025 / Windows 11 Pro | 6+ cores / 32 GB | 1 |
| DC01 | AD DS + DNS | Windows Server 2025 | 2 / 2 GB | 1 |
| HV01, HV02 | Nested Hyper-V hosts with SET-LAB (two members each) | Windows Server 2025 | 4 / 8 GB static | 2 |
| VM-WEB01 | Guest: NIC1+NIC2 in-guest team, OS disk + 10 GB data disk (SCSI 0:1) | Windows Server 2025 gen 2 | 2 / 2 GB | 1 |

## 4. Topology

```mermaid
flowchart LR
    DC["DC01 10.0.100.10"]
    subgraph HV01["HV01 10.0.100.61 — SET-LAB (Ethernet, Ethernet 2)"]
        W["VM-WEB01 10.0.100.80<br/>WEB-TEAM NIC1+NIC2<br/>data disk SCSI 0:1"]
    end
    subgraph HV02["HV02 10.0.100.62 — SET-LAB"]
        W2["(VM-WEB01 after live migration)"]
    end
    SW["LAB-SW 10.0.100.0/24"]
    DC --- SW
    HV01 --- SW
    HV02 --- SW
    W -. "Move-VM" .-> W2
```

## 5. IP Addressing Table

| Device | IPv4 |
|---|---|
| DC01 | 10.0.100.10/24 |
| HV01 | 10.0.100.61/24 |
| HV02 | 10.0.100.62/24 |
| VM-WEB01 (WEB-TEAM) | 10.0.100.80/24 |

## 6. VLAN Table

| VLAN | Subnet | Notes |
|---|---|---|
| untagged | 10.0.100.0/24 | Flat lab segment |

## 7. Configuration Files

| Script | Run on | Purpose |
|---|---|---|
| [scripts/Invoke-LabHostGuestFaults.ps1](scripts/Invoke-LabHostGuestFaults.ps1) | HV01 | Injects faults 1–6 (do not read before solving) |

## 8. Implementation Steps

**Task 1 — Baseline.** Add a 10 GB dynamic data disk to VM-WEB01 at SCSI 0:1 and format it `E:`. Enable Enhanced Session
policy on both hosts. Record a baseline: `diskspd` or a simple `Measure-Command { 1..2000 | % { Set-Content E:\t$_.txt ('x'*4096) } }`
inside the guest; `Get-NetLbfoTeam` in the guest; `Get-VMSwitchTeam` on both hosts; a successful production checkpoint.
Checkpoint HV01, HV02 and DC01 on LABHOST (*Before-Hunt*).

**Task 2 — Inject.** On HV01: `.\Invoke-LabHostGuestFaults.ps1`, then `Move-VM VM-WEB01 -DestinationHost HV02 -IncludeStorage -DestinationStoragePath D:\Hyper-V\VM-WEB01`.

**Task 3 — Hunt.** For every ticket write: symptom → evidence (command + output) → root cause → fix → proof. Host-side commands first:

```powershell
Get-VMHost -ComputerName HV01, HV02 | Format-Table ComputerName, EnableEnhancedSessionMode
Get-VMIntegrationService -VMName VM-WEB01 -ComputerName HV02 | Format-Table Name, Enabled, PrimaryStatusDescription
Get-VM VM-WEB01 -ComputerName HV02 | Format-List CheckpointType, AutomaticStopAction
Get-VMHardDiskDrive -VMName VM-WEB01 -ComputerName HV02 | Format-Table ControllerLocation, Path, MinimumIOPS, MaximumIOPS
Get-VMNetworkAdapter -VMName VM-WEB01 -ComputerName HV02 | Format-Table Name, AllowTeaming, MacAddressSpoofing
Get-VMSwitchTeam -ComputerName HV01, HV02 | Format-Table ComputerName, Name, NetAdapterInterfaceDescription
Get-WinEvent -ComputerName HV02 -LogName Microsoft-Windows-Hyper-V-VMMS-Admin -MaxEvents 30
```

**Task 4 — GPU evidence (T7, T8).** Use E7 and E8 in section 10; with hardware, reproduce them on the lab 04-04-08 host.

## 9. Verification

| # | Criterion | Measure |
|---|---|---|
| 1 | Enhanced session with clipboard file copy works to VM-WEB01 on **both** hosts | VMConnect on HV01 and HV02 |
| 2 | Production checkpoint of VM-WEB01 succeeds; VSS integration OK | `Checkpoint-VM`; `Get-VMIntegrationService` |
| 3 | `Stop-VM VM-WEB01` (without -TurnOff) performs a clean guest shutdown (event 1074 in the guest System log) | Event log |
| 4 | Write test within 20 % of the baseline; no `MaximumIOPS` on the data disk (or an agreed value) | Task 1 test; `Get-VMHardDiskDrive` |
| 5 | Guest team: both members Active | `Get-NetLbfoTeamMember` |
| 6 | SET-LAB on HV01 has two members again | `Get-VMSwitchTeam` |
| 7 | T7 and T8 answered with the correct cause and a runbook | Compare with the answer key |

## 10. Expected Output

Representative output and evidence.

```text
PS> Checkpoint-VM -Name VM-WEB01 -ComputerName HV02
Checkpoint-VM : Checkpoint operation failed for 'VM-WEB01'. Production checkpoints cannot be created for 'VM-WEB01'.

PS> Stop-VM VM-WEB01 -ComputerName HV02
Stop-VM : The virtual machine cannot be shut down because the shutdown integration service is unavailable.

PS> Get-VMSwitchTeam -ComputerName HV01 | fl Name, NetAdapterInterfaceDescription
Name                           : SET-LAB
NetAdapterInterfaceDescription : {Microsoft Hyper-V Network Adapter}
```

```text
E7 (HVGPU01, after BIOS update)
PS> Get-VMHost | fl IovSupport, IovSupportReasons
IovSupport        : False
IovSupportReasons : {The chipset on the system does not do DMA remapping, without which SR-IOV cannot be supported.}
PS> Get-VMAssignableDevice -VMName VM-RENDER01 | fl LocationPath
LocationPath : PCIROOT(40)#PCI(0300)#PCI(0000)
(guest) Device status: This device cannot find enough free resources that it can use. (Code 12)

E8
HVGPU01> Get-VMHostPartitionableGpu | fl PartitionCount ; driver 31.0.15.5222
PartitionCount : 4
HVGPU03> Get-VMHostPartitionableGpu | fl PartitionCount ; driver 31.0.15.4601
PartitionCount : 8
```

## 11. Troubleshooting Scenarios

Answer key — open after you have written your own analysis.

<details><summary>T1 — Enhanced session only on HV01 (fault 1)</summary>

`EnableEnhancedSessionMode` is False on HV02 only; the policy is per host, so the VM's behaviour changed with its location. `Set-VMHost -ComputerName HV02 -EnableEnhancedSessionMode $true`. Add the setting to the host baseline so both cluster/migration partners match.

</details>

<details><summary>T2 — production checkpoint fails (fault 2)</summary>

VSS integration service is disabled and CheckpointType is ProductionOnly, so Hyper-V cannot fall back to a standard checkpoint. Enable VSS (`Enable-VMIntegrationService -Name VSS`); keep ProductionOnly if the policy requires application-consistent checkpoints, or use `Production` (fallback allowed).

</details>

<details><summary>T3 — hard power-off (fault 3)</summary>

Shutdown integration service is disabled: `Stop-VM` without `-TurnOff` fails and host shutdown actions cannot shut the guest down cleanly. Enable it; confirm with `Stop-VM` and event 1074 in the guest.

</details>

<details><summary>T4 — slow writes (fault 4)</summary>

`Get-VMHardDiskDrive` shows `MaximumIOPS 50` on the data disk (Storage QoS cap, normalized 8 KB IOPS). Remove it (`Set-VMHardDiskDrive … -MaximumIOPS 0`) or set an agreed value. A cap set on a disk moves with the VM.

</details>

<details><summary>T5 — guest team degraded (fault 5)</summary>

`AllowTeaming` is Off on the second VM adapter, so the in-guest team cannot use it reliably (MAC changes are blocked). `Set-VMNetworkAdapter -VMName VM-WEB01 -Name NIC2 -AllowTeaming On`; the team member returns to Active.

</details>

<details><summary>T6 — host uplink without redundancy (fault 6)</summary>

SET-LAB on HV01 has one member. `Add-VMSwitchTeamMember -VMSwitchName SET-LAB -NetAdapterName 'Ethernet 2'`. Verify on LABHOST that the corresponding vNIC still has MAC spoofing on.

</details>

<details><summary>T7 — GPU error after BIOS update (E7)</summary>

The BIOS update reset IOMMU/VT-d (DMA remapping) to off: `IovSupport False` with the DMA-remapping reason. Without IOMMU the assigned device cannot get its resources (code 12). Re-enable VT-d/IOMMU (and SR-IOV, Above 4G decoding where the vendor requires it) in firmware, then check MMIO sizing again. Add firmware settings to the post-update checklist.

</details>

<details><summary>T8 — GPU-P live migration blocked (E8)</summary>

Hosts are not homogeneous: partition count 4 vs 8 and different driver versions. Align driver version and partition count (change partition count only with no partition VMs running on that host), confirm a free partition on the target, then retry. Until then, use a planned shutdown and cold move.

</details>

## 12. Final Solution

Both hosts: Enhanced Session policy on, SET-LAB with two members. VM-WEB01: all integration services except Guest
Service Interface enabled, CheckpointType Production (or ProductionOnly with VSS on), no IOPS cap on the data disk,
AllowTeaming On for both adapters, team healthy. GPU runbooks for T7/T8 written.

## 13. Lessons Learned

- Host-scoped settings (Enhanced Session policy, SET members) differ between hosts silently; compare hosts, not only VMs.
- Integration services underpin checkpoints, shutdown and monitoring — check them before blaming the guest.
- Storage QoS and adapter settings travel with the VM; review them after every migration complaint.
- Firmware updates can reset IOMMU/SR-IOV; GPU-P migration is a homogeneity check.

## 14. Cleanup and Reset

1. Revert HV01, HV02 and DC01 to *Before-Hunt* on LABHOST, or fix all faults (section 12).
2. Move VM-WEB01 back to HV01 if needed; remove the data disk added in Task 1 if you do not need it.
3. Remove test checkpoints of VM-WEB01 (`Get-VMSnapshot VM-WEB01 | Remove-VMSnapshot`).
