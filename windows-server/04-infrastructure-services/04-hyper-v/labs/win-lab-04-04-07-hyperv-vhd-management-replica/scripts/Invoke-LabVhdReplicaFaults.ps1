#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Injects the five faults of lab 04-04-07 (virtual disks and Hyper-V Replica). Run on HV01. Do not read before
    solving the lab.

.EXAMPLE
    .\Invoke-LabVhdReplicaFaults.ps1 -Fault All -WhatIf

.NOTES
    Lab: win-lab-04-04-07-hyperv-vhd-management-replica. Lab-owned VMs only. Static review only.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$Root = 'D:\Hyper-V\VHDs',
    [string]$ReplicaServer = 'HV02',
    [ValidateSet('1', '2', '3', '4', '5', 'All')][string]$Fault = 'All'
)

$ErrorActionPreference = 'Stop'
function Test-Selected([string]$n) { $Fault -eq 'All' -or $Fault -eq $n }

if ((Test-Selected '1') -and $PSCmdlet.ShouldProcess('VM-TEST01 parent', 'Fault 1')) {
    # A second VM on its own parent copy; the parent is then "tidied up" into another folder.
    $p = Join-Path $Root 'Parents\WS2025-Test-Parent.vhdx'
    $child = Join-Path $Root 'VM-TEST01-OS.vhdx'
    if (Test-Path $p) {
        if (-not (Test-Path $child)) { New-VHD -Path $child -ParentPath $p -Differencing | Out-Null }
        if (-not (Get-VM VM-TEST01 -ErrorAction SilentlyContinue)) { New-VM -Name VM-TEST01 -Generation 2 -MemoryStartupBytes 1GB -VHDPath $child | Out-Null }
        New-Item -ItemType Directory -Path (Join-Path $Root 'Archive') -Force | Out-Null
        Move-Item -Path $p -Destination (Join-Path $Root 'Archive\WS2025-Test-Parent.vhdx')
    }
}
if ((Test-Selected '2') -and $PSCmdlet.ShouldProcess('VM-FS01-Data.vhdx', 'Fault 2')) {
    Stop-VM -Name VM-FS01 -Force
    Resize-VHD -Path (Join-Path $Root 'VM-FS01-Data.vhdx') -SizeBytes 40GB
    Start-VM -Name VM-FS01
}
if ((Test-Selected '3') -and $PSCmdlet.ShouldProcess($ReplicaServer, 'Fault 3')) {
    Invoke-Command -ComputerName $ReplicaServer -ScriptBlock {
        Disable-NetFirewallRule -DisplayName 'Hyper-V Replica HTTP Listener (TCP-In)'
    }
}
if ((Test-Selected '4') -and $PSCmdlet.ShouldProcess('VM-FS01 replication', 'Fault 4')) {
    Set-VMReplication -VMName VM-FS01 -RecoveryHistory 0 -VSSSnapshotFrequencyHour 0
}
if ((Test-Selected '5') -and $PSCmdlet.ShouldProcess('VM-FS01 new disk', 'Fault 5')) {
    $new = Join-Path $Root 'VM-FS01-Logs.vhdx'
    if (-not (Test-Path $new)) { New-VHD -Path $new -SizeBytes 8GB -Dynamic | Out-Null }
    Add-VMHardDiskDrive -VMName VM-FS01 -Path $new -ControllerType SCSI
}
Write-Output "Faults '$Fault' injected."
