#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Injects the faults of lab 04-04-08 (DDA and GPU partitioning) on HVGPU01. Do not read before solving the lab.

.DESCRIPTION
    Expects the end state of lab 04-04-05 Tasks 3-6: VM-GPU01 with a DDA device (location path in -LocationPath),
    VM-VDI01 and VM-VDI02 with GPU partitions. All VMs are stopped first. -Fault 1..4 or All. Supports -WhatIf.

.EXAMPLE
    .\Invoke-LabDeviceFaults.ps1 -LocationPath 'PCIROOT(40)#PCI(0300)#PCI(0000)' -Fault All -WhatIf

.NOTES
    Lab: win-lab-04-04-08-hyperv-dda-gpu-p-operations. Lab-owned host only. Static review only - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][string]$LocationPath,
    [ValidateSet('1', '2', '3', '4', 'All')][string]$Fault = 'All'
)

$ErrorActionPreference = 'Stop'
function Test-Selected([string]$n) { $Fault -eq 'All' -or $Fault -eq $n }
Stop-VM -Name VM-GPU01, VM-VDI01, VM-VDI02 -Force -ErrorAction SilentlyContinue

if ((Test-Selected '1') -and $PSCmdlet.ShouldProcess('VM-GPU01', 'Fault 1')) {
    # "Maintenance": the device is taken back and the VM's stop action is reset to the default.
    Remove-VMAssignableDevice -LocationPath $LocationPath -VMName VM-GPU01
    Set-VM -Name VM-GPU01 -AutomaticStopAction Save
}
if ((Test-Selected '2') -and $PSCmdlet.ShouldProcess('VM-GPU01', 'Fault 2')) {
    Set-VM -Name VM-GPU01 -HighMemoryMappedIoSpace 512MB
}
if ((Test-Selected '3') -and $PSCmdlet.ShouldProcess($LocationPath, 'Fault 3')) {
    Mount-VMHostAssignableDevice -LocationPath $LocationPath
}
if ((Test-Selected '4') -and $PSCmdlet.ShouldProcess('VM-VDI02', 'Fault 4')) {
    Remove-VMGpuPartitionAdapter -VMName VM-VDI02
    Set-VM -Name VM-VDI02 -AutomaticStopAction Save
}
Write-Output "Faults '$Fault' injected. Start with ticket T1 in the README."
