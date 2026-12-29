# Lab 04-04-08 — Hyper-V DDA and GPU Partitioning Operations: Re-assignment, MMIO Sizing, Partition Counts and Migration Readiness Under Faults

| Item | Value |
|---|---|
| Lab ID | `win-lab-04-04-08-hyperv-dda-gpu-p-operations` |
| Track / Module | Windows Server — [04-04 Hyper-V](../../README.md) |
| Level | Intermediate (lab.yaml `level: intermediate`) — operations with four injected faults |
| Difficulty | Advanced |
| Estimated time | 150 minutes |
| Platforms | Physical Hyper-V host(s), Windows Server 2025; desk-check mode without hardware |
| Requirements | End state of [lab 04-04-05](../win-lab-04-04-05-hyperv-dda-gpu-partitioning-basics/README.md); optional identical second host for Task 3 |
| Exam mapping | Modern AZ-802 3.1.f device assignment, 3.1.g GPU partitioning — confirm on learn.microsoft.com |
| Scope | Modern — Windows Server 2025 Hyper-V |
| Validation status | Static review — not executed by the authors; outputs and evidence blocks are representative |

## 1. Objective

- Restore a DDA assignment after maintenance in the correct order (host device state → VM settings → assignment).
- Size MMIO space from measured device needs and recognise MMIO exhaustion in the guest.
- Re-add GPU partitions, check `ValidPartitionCounts` and per-VM partition adapters.
- Decide whether a GPU-P VM can live-migrate to another host (homogeneity check) and why a DDA VM cannot.

## 2. Scenario

During a firmware maintenance window a technician removed the GPU from VM-GPU01 "to be safe", changed some VM settings
back to defaults and re-enabled the card on the host. Monday morning: four tickets.

| Ticket | Text |
|---|---|
| T1 | "Can't re-attach the training GPU to VM-GPU01 — PowerShell refuses." |
| T2 | "After that was fixed the GPU shows a yellow mark in VM-GPU01." |
| T3 | "VM-VDI02 has no GPU any more." |
| T4 | "Can we move VM-VDI01 to HVGPU02 during the next patch night?" |

## 3. Required Devices

| Device | Role | Hardware / image | Qty |
|---|---|---|---|
| HVGPU01 | Physical Hyper-V host | Windows Server 2025, DDA device + GPU-P GPU | 1 |
| HVGPU02 | Optional migration target | Same GPU model, driver version and partition count | 0–1 |
| VM-GPU01, VM-VDI01, VM-VDI02 | Guests from lab 04-04-05 | Gen 2, static memory | 3 |

**Desk-check mode:** if you have no hardware, read each evidence block in section 10 as if you had run the command.

## 4. Topology

```mermaid
flowchart LR
    subgraph H1["HVGPU01 10.0.100.65"]
        D1["PCIe device<br/>PCIROOT(40)#PCI(0300)#PCI(0000)"]
        G1["GPU-P GPU, 2 partitions"]
        V1["VM-GPU01"]
        V2["VM-VDI01"]
        V3["VM-VDI02"]
    end
    subgraph H2["HVGPU02 10.0.100.66 (optional)"]
        G2["Same GPU, same driver, same partition count?"]
    end
    D1 -. "DDA (T1/T2)" .-> V1
    G1 --> V2
    G1 -. "T3" .-> V3
    V2 -. "live migration? (T4)" .-> H2
```

## 5. IP Addressing Table

| Device | IPv4 |
|---|---|
| HVGPU01 | 10.0.100.65/24 |
| HVGPU02 | 10.0.100.66/24 |
| VM-GPU01 / VM-VDI01 / VM-VDI02 | 10.0.100.91 / .92 / .93 |

## 6. VLAN Table

| VLAN | Subnet | Notes |
|---|---|---|
| untagged | 10.0.100.0/24 | Live migration uses the same network in this lab |

## 7. Configuration Files

| Script | Run on | Purpose |
|---|---|---|
| [scripts/Invoke-LabDeviceFaults.ps1](scripts/Invoke-LabDeviceFaults.ps1) | HVGPU01 | Injects faults 1–4 (do not read before solving) |
| [Survey script from lab 04-04-05](../win-lab-04-04-05-hyperv-dda-gpu-partitioning-basics/scripts/Get-LabDeviceAssignmentReport.ps1) | HVGPU01 | Before/after evidence |

## 8. Implementation Steps

**Task 1 — Baseline evidence.** Run the survey and save it (`survey-healthy.txt`). Note the device's MMIO need.

**Task 2 — Inject and triage.**

```powershell
.\Invoke-LabDeviceFaults.ps1 -LocationPath '<location path from the survey>' -Fault All
..\..\win-lab-04-04-05-hyperv-dda-gpu-partitioning-basics\scripts\Get-LabDeviceAssignmentReport.ps1 | Tee-Object survey-faulted.txt
Compare-Object (Get-Content survey-healthy.txt) (Get-Content survey-faulted.txt)
```

Work through T1 → T3 using only evidence; write symptom → evidence → cause → fix for each.

**Task 3 — Migration readiness (T4).** On both hosts:

```powershell
Get-VMHostPartitionableGpu | Format-List Name, PartitionCount, ValidPartitionCounts
Get-CimInstance Win32_VideoController | Format-Table Name, DriverVersion
Get-VMHost | Format-List VirtualMachineMigrationEnabled, VirtualMachineMigrationAuthenticationType
Compare-VM -Name VM-VDI01 -DestinationHost HVGPU02 | Select-Object -ExpandProperty Incompatibilities
```

With identical hardware, driver and partition count and a free partition on the target, run
`Move-VM -Name VM-VDI01 -DestinationHost HVGPU02 -IncludeStorage -DestinationStoragePath D:\Hyper-V\VM-VDI01`.
Try `Compare-VM -Name VM-GPU01 -DestinationHost HVGPU02` and explain the result.

## 9. Verification

| # | Criterion | Measure |
|---|---|---|
| 1 | VM-GPU01: AutomaticStopAction TurnOff, device assigned, VM starts | `Get-VM \| fl AutomaticStopAction`; `Get-VMAssignableDevice -VMName VM-GPU01` |
| 2 | VM-GPU01 HighMMIO ≥ device need + 512 MB; guest device status OK | Survey; Device Manager / `Get-PnpDevice -Class Display` in guest |
| 3 | Host no longer lists the device as present; `Get-VMHostAssignableDevice` empty after assignment | Survey |
| 4 | VM-VDI01 and VM-VDI02 each have one partition adapter and start | `Get-VMGpuPartitionAdapter` |
| 5 | Written decision for T4 with the three homogeneity checks and the `Compare-VM` output | Task 3 notes |

## 10. Expected Output

Representative evidence blocks (also used in desk-check mode).

```text
E1 PS> Add-VMAssignableDevice -LocationPath 'PCIROOT(40)#PCI(0300)#PCI(0000)' -VMName VM-GPU01
Add-VMAssignableDevice : The operation failed. The device is not available for assignment. It must first be dismounted from the host.

E2 PS> Get-VM VM-GPU01 | fl AutomaticStopAction, LowMemoryMappedIoSpace, HighMemoryMappedIoSpace
AutomaticStopAction     : Save
LowMemoryMappedIoSpace  : 3221225472
HighMemoryMappedIoSpace : 536870912

E3 (guest) PS> Get-PnpDevice -Class Display | ft FriendlyName, Status, Problem
FriendlyName   Status Problem
------------   ------ -------
<vendor GPU>   Error  CM_PROB_NORMAL_CONFLICT

E4 PS> Get-VMGpuPartitionAdapter -VMName VM-VDI01, VM-VDI02 | ft VMName
VMName
------
VM-VDI01
```

## 11. Troubleshooting Scenarios

<details><summary>T1 — assignment refused (faults 1 and 3)</summary>

E1: the device is mounted on the host again (fault 3) — `Disable-PnpDevice`, `Dismount-VMHostAssignableDevice -Force -LocationPath …`. E2: AutomaticStopAction is Save (fault 1); a VM with an assigned device must use TurnOff — `Set-VM -AutomaticStopAction TurnOff`. Then `Add-VMAssignableDevice`.

</details>

<details><summary>T2 — device error in the guest (fault 2)</summary>

E2 shows HighMemoryMappedIoSpace 512 MB (the default) while the device needs far more (survey `MmioMB`); E3 shows a resource conflict (code 12 in Device Manager). Stop the VM, `Set-VM -HighMemoryMappedIoSpace <need + 512 MB>`, start.

</details>

<details><summary>T3 — VDI VM without GPU (fault 4)</summary>

E4 lists only VM-VDI01. `Add-VMGpuPartitionAdapter -VMName VM-VDI02` (VM off) and restore `-AutomaticStopAction TurnOff`. If it fails, check that a partition is free (`PartitionCount` vs VMs using partitions) and the VM configuration version.

</details>

<details><summary>T4 — migration decision</summary>

GPU-P VMs can live-migrate on Windows Server 2025 when both hosts have the same GPU model, the same driver version and the same partition count, a partition is free on the target, and the CPUs support the required IOMMU DMA tracking. If any differ, plan a shutdown and cold move (or restart on the other host). VM-GPU01 (DDA) cannot live-migrate at all — `Compare-VM` reports the assigned device as incompatible; plan downtime.

</details>

## 12. Final Solution

HVGPU01: DDA device dismounted from the host and assigned to VM-GPU01 (TurnOff, guest-controlled cache types, MMIO
sized from the survey); GPU partitioned with a valid count; VM-VDI01 and VM-VDI02 each with one partition adapter and
TurnOff. Written migration runbook for T4.

## 13. Lessons Learned

- DDA has an order: disable on host → dismount → VM off with TurnOff → assign; reversing any step fails.
- MMIO defaults are sized for synthetic devices, not GPUs; take the number from the survey.
- GPU-P adapters are per VM and are lost silently when someone "cleans up"; include them in configuration baselines.
- Live migration of GPU-P VMs is a homogeneity question; DDA VMs never live-migrate.

## 14. Cleanup and Reset

1. Keep the repaired state for lab 04-04-09, or reset to host-only: stop the VMs, `Remove-VMAssignableDevice`, `Mount-VMHostAssignableDevice`, `Enable-PnpDevice`, `Remove-VMGpuPartitionAdapter` on each VDI VM.
2. Delete `survey-faulted.txt` and keep `survey-healthy.txt` as the baseline.
3. If you moved VM-VDI01 to HVGPU02, move it back or remove it there.
