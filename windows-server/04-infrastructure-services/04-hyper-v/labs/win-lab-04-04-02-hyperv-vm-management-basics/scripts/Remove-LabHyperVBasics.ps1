#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Removes the VMs, disks, exports and switches created by lab win-lab-04-04-02-hyperv-vm-management-basics.

.DESCRIPTION
    Turns off and deletes the named VMs with their checkpoints, deletes their differencing VHDX files
    and the export folder, and (with -RemoveSwitches) the LAB-INT and LAB-PRIV switches. LAB-EXT is
    kept unless -RemoveExternalSwitch is also given (it carries HV01's management IP).
    The parent VHDX is never deleted.

.PARAMETER Name
    VM names. Default VM-APP01, VM-APP02, VM-APP01-COPY, VM-LNX01.

.PARAMETER ExportPath
    Export folder to delete. Default D:\Exports.

.PARAMETER RemoveSwitches
    Remove LAB-INT and LAB-PRIV.

.PARAMETER RemoveExternalSwitch
    Also remove LAB-EXT (run from the VM console).

.EXAMPLE
    .\Remove-LabHyperVBasics.ps1 -RemoveSwitches -WhatIf

.NOTES
    Lab: win-lab-04-04-02-hyperv-vm-management-basics. Static review only - not executed.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [string[]]$Name = @('VM-APP01', 'VM-APP02', 'VM-APP01-COPY', 'VM-LNX01'),
    [ValidatePattern('^[A-Za-z]:\\')][string]$ExportPath = 'D:\Exports',
    [switch]$RemoveSwitches,
    [switch]$RemoveExternalSwitch
)

$ErrorActionPreference = 'Stop'

foreach ($vm in Get-VM -Name $Name -ErrorAction SilentlyContinue) {
    if ($PSCmdlet.ShouldProcess($vm.Name, 'Turn off, remove checkpoints, delete VM and its VHDX files')) {
        $disks = (Get-VMHardDiskDrive -VM $vm).Path
        Stop-VM -VM $vm -TurnOff -Force -ErrorAction SilentlyContinue
        Get-VMSnapshot -VM $vm | Remove-VMSnapshot
        while ((Get-VM -Id $vm.Id).Status -match 'Merging') { Start-Sleep -Seconds 2 }
        Remove-VM -VM $vm -Force
        $disks | Where-Object { $_ -and (Test-Path $_) } | Remove-Item -Force
    }
}
if ((Test-Path $ExportPath) -and $PSCmdlet.ShouldProcess($ExportPath, 'Delete export folder')) {
    Remove-Item -Path $ExportPath -Recurse -Force
}
if ($RemoveSwitches) {
    foreach ($sw in 'LAB-INT', 'LAB-PRIV') {
        if ((Get-VMSwitch -Name $sw -ErrorAction SilentlyContinue) -and $PSCmdlet.ShouldProcess($sw, 'Remove switch')) {
            Remove-VMSwitch -Name $sw -Force
        }
    }
}
if ($RemoveExternalSwitch -and (Get-VMSwitch -Name LAB-EXT -ErrorAction SilentlyContinue) -and
    $PSCmdlet.ShouldProcess('LAB-EXT', 'Remove external switch (management IP returns to the NIC)')) {
    Remove-VMSwitch -Name LAB-EXT -Force
}
