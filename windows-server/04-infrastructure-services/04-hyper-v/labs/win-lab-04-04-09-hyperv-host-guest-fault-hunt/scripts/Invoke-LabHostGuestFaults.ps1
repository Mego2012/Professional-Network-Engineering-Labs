#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Injects faults 1-6 of lab 04-04-09 into the two-host environment (HV01, HV02, VM-WEB01). Run on HV01.
    Do not read before solving the lab. Faults 7-8 (GPU) are evidence-based and need no injection.

.EXAMPLE
    .\Invoke-LabHostGuestFaults.ps1 -WhatIf

.NOTES
    Lab: win-lab-04-04-09-hyperv-host-guest-fault-hunt. Lab-owned VMs and hosts only. Static review only.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$VMName = 'VM-WEB01',
    [string]$PeerHost = 'HV02',
    [string]$SwitchName = 'SET-LAB',
    [string]$SecondMember = 'Ethernet 2'
)

$ErrorActionPreference = 'Stop'

if ($PSCmdlet.ShouldProcess($PeerHost, 'Fault 1')) {
    Invoke-Command -ComputerName $PeerHost -ScriptBlock { Set-VMHost -EnableEnhancedSessionMode $false }
}
if ($PSCmdlet.ShouldProcess($VMName, 'Fault 2')) {
    Disable-VMIntegrationService -VMName $VMName -Name VSS
    Set-VM -Name $VMName -CheckpointType ProductionOnly
}
if ($PSCmdlet.ShouldProcess($VMName, 'Fault 3')) {
    Disable-VMIntegrationService -VMName $VMName -Name Shutdown
}
if ($PSCmdlet.ShouldProcess($VMName, 'Fault 4')) {
    $d = Get-VMHardDiskDrive -VMName $VMName | Where-Object ControllerLocation -eq 1 | Select-Object -First 1
    if (-not $d) { $d = Get-VMHardDiskDrive -VMName $VMName | Select-Object -First 1 }
    $d | Set-VMHardDiskDrive -MaximumIOPS 50
}
if ($PSCmdlet.ShouldProcess($VMName, 'Fault 5')) {
    Get-VMNetworkAdapter -VMName $VMName | Select-Object -Last 1 | Set-VMNetworkAdapter -AllowTeaming Off
}
if ($PSCmdlet.ShouldProcess($SwitchName, 'Fault 6')) {
    Remove-VMSwitchTeamMember -VMSwitchName $SwitchName -NetAdapterName $SecondMember
}
Write-Output 'Faults 1-6 injected.'
