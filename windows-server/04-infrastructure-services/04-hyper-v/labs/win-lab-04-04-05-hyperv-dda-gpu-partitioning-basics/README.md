# Lab 04-04-05 — Hyper-V Device Assignment Basics: Survey a Host for DDA and GPU Partitioning, Prepare and Assign

| Item | Value |
|---|---|
| Lab ID | `win-lab-04-04-05-hyperv-dda-gpu-partitioning-basics` |
| Track / Module | Windows Server — [04-04 Hyper-V](../../README.md) |
| Level | Fundamentals (lab.yaml `level: fundamentals`) — guided survey, preparation and assignment |
| Difficulty | Intermediate |
| Estimated time | 120 minutes |
| Platforms | Physical Hyper-V host (Windows Server 2025) — DDA and GPU-P cannot be done inside a nested host |
| Requirements | IOMMU + SR-IOV in firmware; a spare PCIe GPU or NVMe device for DDA; a GPU-P-capable GPU with vendor host driver for the GPU-P part; without hardware do Tasks 1–3 and read the rest |
| Exam mapping | Modern AZ-802 3.1.f device assignment, 3.1.g GPU partitioning — confirm on learn.microsoft.com |
| Scope | Modern — Windows Server 2025 Hyper-V |
| Validation status | Static review — not executed by the authors; outputs are representative |

## 1. Objective

- Survey a host: IOMMU/SR-IOV support, candidate devices, **location paths** and MMIO requirements.
- Prepare a VM for **Discrete Device Assignment**: `AutomaticStopAction TurnOff`, guest-controlled cache types, low/high **MMIO space**.
- Dismount a device from the host, assign it to a VM, verify it in the guest and return it.
- List **partitionable GPUs**, set a valid **partition count** and give two VMs a **GPU partition**.
- Explain which VM features each option removes (save/restore, live migration, dynamic memory).

## 2. Scenario

The engineering team wants one VM with a whole GPU for model training and the VDI team wants GPU acceleration for
several desktops. Before buying more cards, the virtualization team checks what the current test server can do and
documents the exact procedure for both options.

## 3. Required Devices

| Device | Role | Image / hardware | Qty |
|---|---|---|---|
| HVGPU01 | Physical Hyper-V host | Windows Server 2025, 8+ cores, 32+ GB RAM, IOMMU, 1–2 PCIe GPUs or a spare NVMe | 1 |
| VM-GPU01 | DDA guest | Windows Server 2025 gen 2, 4 vCPU, 8 GB static | 1 |
| VM-VDI01, VM-VDI02 | GPU-P guests | Windows 11 Enterprise evaluation gen 2, 2 vCPU, 4 GB static, config version 12.0 | 2 |

**Safety:** never dismount the GPU or NVMe that the host itself boots or displays from. Use a second device or work
through a remote session with the host's console on the onboard adapter. Firmware settings and vendor drivers differ;
follow the server vendor's documentation.

## 4. Topology

```mermaid
flowchart LR
    subgraph HVGPU01["HVGPU01 (physical) 10.0.100.65"]
        G1["GPU #1 (PCIe)<br/>dismounted → DDA"]
        G2["GPU #2 SR-IOV<br/>PartitionCount 2"]
        V1["VM-GPU01<br/>whole GPU #1"]
        V2["VM-VDI01<br/>partition 1"]
        V3["VM-VDI02<br/>partition 2"]
    end
    G1 --> V1
    G2 --> V2
    G2 --> V3
```

## 5. IP Addressing Table

| Device | IPv4 | Notes |
|---|---|---|
| HVGPU01 | 10.0.100.65/24 | Management, external switch `LAB-EXT` |
| VM-GPU01 | 10.0.100.91/24 | — |
| VM-VDI01 | 10.0.100.92/24 | — |
| VM-VDI02 | 10.0.100.93/24 | — |

## 6. VLAN Table

| VLAN | Subnet | Notes |
|---|---|---|
| untagged | 10.0.100.0/24 | Lab segment; no tagging needed |

## 7. Configuration Files

| Script | Run on | Purpose |
|---|---|---|
| [scripts/Get-LabDeviceAssignmentReport.ps1](scripts/Get-LabDeviceAssignmentReport.ps1) | HVGPU01 | Read-only survey: host support, candidate devices, location paths, MMIO, partitionable GPUs, per-VM state |

Microsoft also publishes the `SurveyDDA.ps1` script (Virtualization-Documentation repository on GitHub) that states
per device whether it can be assigned; review any downloaded script before running it.

## 8. Implementation Steps

**Task 1 — Survey (HVGPU01).**

```powershell
.\Get-LabDeviceAssignmentReport.ps1 | Tee-Object C:\Lab\survey-before.txt
```

Record: `IovSupport` and its reasons, each candidate device's `LocationPath` and `MmioMB`, and whether
`Get-VMHostPartitionableGpu` lists anything.

**Task 2 — Create the VMs.** Three generation 2 VMs with static memory (`-MemoryStartupBytes`, `Set-VMMemory -DynamicMemoryEnabled $false`).
Check `Get-VM | ft Name, Version` — GPU-P needs configuration version 12.0 (`Update-VMVersion` if a VM was imported from an older host).

**Task 3 — Prepare VM-GPU01 for DDA (VM off).**

```powershell
Set-VM -Name VM-GPU01 -AutomaticStopAction TurnOff
Set-VM -Name VM-GPU01 -GuestControlledCacheTypes $true -LowMemoryMappedIoSpace 3GB -HighMemoryMappedIoSpace 33280MB
Get-VM VM-GPU01 | Format-List AutomaticStopAction, GuestControlledCacheTypes, LowMemoryMappedIoSpace, HighMemoryMappedIoSpace
```

High MMIO = sum of the device's needs from the survey + 512 MB headroom (here an example of a 32 GB BAR). The default
is 128 MB low / 512 MB high per VM — too small for most GPUs.

**Task 4 — Dismount and assign (VM off).**

```powershell
$dev = Get-PnpDevice -PresentOnly -Class Display | Where-Object FriendlyName -like '*<second GPU name>*'
$loc = (Get-PnpDeviceProperty -InstanceId $dev.InstanceId -KeyName DEVPKEY_Device_LocationPaths).Data[0]
Disable-PnpDevice -InstanceId $dev.InstanceId -Confirm:$false
Dismount-VMHostAssignableDevice -LocationPath $loc -Force
Add-VMAssignableDevice -LocationPath $loc -VMName VM-GPU01
Start-VM VM-GPU01
```

`-Force` is needed when the vendor provides no partitioning/mitigation driver — acceptable for a trusted lab guest.
In VM-GPU01 install the vendor driver and check Device Manager. Try `Checkpoint-VM VM-GPU01` and `Save-VM` — both refuse
while a device is assigned.

**Task 5 — Return the device.**

```powershell
Stop-VM VM-GPU01
Remove-VMAssignableDevice -LocationPath $loc -VMName VM-GPU01
Mount-VMHostAssignableDevice -LocationPath $loc
Enable-PnpDevice -InstanceId $dev.InstanceId -Confirm:$false
```

**Task 6 — GPU partitioning (VMs off).**

```powershell
Get-VMHostPartitionableGpu | Format-List Name, ValidPartitionCounts, PartitionCount
$gpu = (Get-VMHostPartitionableGpu)[0].Name
Set-VMHostPartitionableGpu -Name $gpu -PartitionCount 2         # must be a value from ValidPartitionCounts
'VM-VDI01', 'VM-VDI02' | ForEach-Object {
    Set-VM -Name $_ -AutomaticStopAction TurnOff
    Add-VMGpuPartitionAdapter -VMName $_
}
Get-VMGpuPartitionAdapter -VMName VM-VDI01, VM-VDI02 | Format-Table VMName, MinPartitionVRAM, MaxPartitionVRAM
Start-VM VM-VDI01, VM-VDI02
```

Install the vendor's guest driver in each VDI VM. Windows Admin Center's *GPUs* tool shows the same state graphically.

## 9. Verification

| # | Criterion | Measure |
|---|---|---|
| 1 | Survey saved with location paths and MMIO for every candidate | `C:\Lab\survey-before.txt` |
| 2 | VM-GPU01 shows TurnOff, cache types on, MMIO ≥ device need + 512 MB | `Get-VM \| fl …` |
| 3 | Assigned device visible in VM-GPU01, absent on the host; `Get-VMAssignableDevice` lists it | Task 4 |
| 4 | Device back on the host after Task 5 (`Status OK`) | `Get-PnpDevice` |
| 5 | Each VDI VM has one GPU partition and sees a GPU in Device Manager | Task 6 |
| 6 | You can list three features lost with DDA and the live-migration conditions for GPU-P | Lessons learned |

## 10. Expected Output

Representative output (device names and values depend on your hardware).

```text
== Host
Computer          : HVGPU01
OS                : Microsoft Windows Server 2025 Datacenter Evaluation
IovSupport        : True
IovSupportReasons :

== Candidate devices (Display, SCSIAdapter/NVMe)
Class       Name                         Status LocationPath                          MmioMB
-----       ----                         ------ ------------                          ------
Display     Microsoft Basic Display ...  OK     PCIROOT(0)#PCI(0200)                  16
Display     <vendor GPU>                 OK     PCIROOT(40)#PCI(0300)#PCI(0000)       32800

PS> Get-VMHostPartitionableGpu | fl Name, ValidPartitionCounts, PartitionCount
Name                 : \\?\PCI#VEN_xxxx&DEV_xxxx...
ValidPartitionCounts : {1, 2, 4, 8}
PartitionCount       : 2
```

## 11. Troubleshooting Scenarios

| Symptom | Likely cause | Check / fix |
|---|---|---|
| `Dismount-VMHostAssignableDevice` fails: device not disabled | PnP device still enabled | `Disable-PnpDevice` first |
| Dismount refused without `-Force` | No vendor mitigation driver | Use `-Force` for trusted guests only, or get the vendor's driver |
| `Add-VMAssignableDevice` refused | VM running, or AutomaticStopAction is Save | Stop the VM; `Set-VM -AutomaticStopAction TurnOff` |
| Guest shows the GPU with code 12 | MMIO too small | Raise `-HighMemoryMappedIoSpace` |
| `IovSupport False`, reasons mention IOMMU | IOMMU/SR-IOV off in firmware, or this is a nested host | Firmware settings; use physical hardware |
| `Get-VMHostPartitionableGpu` empty | GPU not GPU-P capable, missing vendor host driver | Support list, vendor driver |
| `Set-VMHostPartitionableGpu` error | Count not in `ValidPartitionCounts`, or VMs using partitions are running | Pick a valid value; stop the VMs |

## 12. Final Solution

After Task 6: GPU #1 returned to the host (or still assigned to VM-GPU01 if you keep it), GPU #2 split into two
partitions used by VM-VDI01 and VM-VDI02, all three VMs with AutomaticStopAction TurnOff and static memory.

## 13. Lessons Learned

- Survey first: IOMMU support, location path and MMIO size decide whether DDA works at all.
- DDA gives one VM a whole device and removes save/restore, checkpoints with memory state, live migration and dynamic memory.
- GPU-P shares a GPU in fixed slices, needs Windows Server 2025, supported hardware and drivers, and can live-migrate between homogeneous hosts.
- Always keep the host's own boot and console devices out of assignment.

## 14. Cleanup and Reset

1. Stop the VMs; `Remove-VMGpuPartitionAdapter -VMName VM-VDI01, VM-VDI02`; `Set-VMHostPartitionableGpu -Name $gpu -PartitionCount 1` if you want the GPU unpartitioned.
2. If a device is still assigned: `Remove-VMAssignableDevice`, `Mount-VMHostAssignableDevice`, `Enable-PnpDevice` (Task 5).
3. `Remove-VM VM-GPU01, VM-VDI01, VM-VDI02 -Force` and delete their folders.
4. Run the survey again and compare with `survey-before.txt` — the host must match its original state.
