#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Creates generation 2 VMs on differencing disks of a sysprepped parent VHDX (HV01).

.DESCRIPTION
    - Marks the parent VHDX read-only (a changed parent breaks every child).
    - For each VM name creates a differencing VHDX, a generation 2 VM with Secure Boot,
      dynamic memory (startup/minimum/maximum, buffer, weight), production checkpoints without
      automatic checkpoints, and connects it to the chosen switch.
    - Enables the Guest Service Interface integration service (disabled by default) and,
      with -DisableTimeSync, turns off Time Synchronization (use for domain controllers).

.PARAMETER Name
    One or more VM names, for example VM-APP01, VM-APP02.

.PARAMETER ParentVhd
    Sysprepped Windows Server 2022/2025 VHDX (generalized, OOBE).

.PARAMETER SwitchName
    Switch to connect to. Default LAB-INT.

.PARAMETER StartupGB
    Startup memory in GB. Default 2. Minimum is 1 GB below startup (512 MB floor), maximum 4 GB.

.PARAMETER DisableTimeSync
    Disable the Time Synchronization integration service.

.EXAMPLE
    .\New-LabDifferencingVM.ps1 -Name VM-APP01, VM-APP02 -ParentVhd D:\Hyper-V\VHDs\WS2022-Parent.vhdx -WhatIf

.NOTES
    Lab: win-lab-04-04-02-hyperv-vm-management-basics. Static review only - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][ValidatePattern('^[A-Za-z0-9-]{1,15}$')][string[]]$Name,
    [Parameter(Mandatory)][ValidatePattern('\.vhdx$')][string]$ParentVhd,
    [ValidateNotNullOrEmpty()][string]$SwitchName = 'LAB-INT',
    [ValidateRange(1, 16)][int]$StartupGB = 2,
    [switch]$DisableTimeSync
)

$ErrorActionPreference = 'Stop'
if (-not (Test-Path $ParentVhd)) { throw "Parent VHDX not found: $ParentVhd" }
$vhdRoot = (Get-VMHost).VirtualHardDiskPath

$parent = Get-Item $ParentVhd
if (-not $parent.IsReadOnly -and $PSCmdlet.ShouldProcess($ParentVhd, 'Mark parent VHDX read-only')) {
    $parent.IsReadOnly = $true
}

foreach ($vm in $Name) {
    $child = Join-Path $vhdRoot "$vm.vhdx"
    if (-not (Test-Path $child) -and $PSCmdlet.ShouldProcess($child, "Create differencing disk of $ParentVhd")) {
        New-VHD -Path $child -ParentPath $ParentVhd -Differencing | Out-Null
    }
    if (Get-VM -Name $vm -ErrorAction SilentlyContinue) { Write-Verbose "$vm exists"; continue }
    if ($PSCmdlet.ShouldProcess($vm, "Create generation 2 VM on $SwitchName")) {
        $startup = [int64]$StartupGB * 1GB
        $minimum = [math]::Max(512MB, $startup - 1GB)
        New-VM -Name $vm -Generation 2 -MemoryStartupBytes $startup -VHDPath $child -SwitchName $SwitchName | Out-Null
        Set-VM -Name $vm -ProcessorCount 2 -DynamicMemory -MemoryMinimumBytes $minimum -MemoryMaximumBytes 4GB `
            -CheckpointType Production -AutomaticCheckpointsEnabled $false -AutomaticStopAction ShutDown
        Set-VMMemory -VMName $vm -Buffer 20 -Priority 50
        Set-VMFirmware -VMName $vm -EnableSecureBoot On -SecureBootTemplate MicrosoftWindows
        Enable-VMIntegrationService -VMName $vm -Name 'Guest Service Interface'
        if ($DisableTimeSync) { Disable-VMIntegrationService -VMName $vm -Name 'Time Synchronization' }
    }
}

Get-VM -Name $Name -ErrorAction SilentlyContinue |
    Format-Table Name, Generation, State, DynamicMemoryEnabled, MemoryStartup, CheckpointType
