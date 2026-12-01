#Requires -Version 5.1
#Requires -RunAsAdministrator
#Requires -Modules Hyper-V
<#
.SYNOPSIS
    Prepares VMs on the physical lab host to run Hyper-V (nested virtualization).

.DESCRIPTION
    For each VM (which must be stopped): exposes virtualization extensions,
    disables dynamic memory and sets static memory, connects the first vNIC to
    the lab switch in trunk mode with the given VLAN list, and enables MAC address
    spoofing so frames from nested VMs are forwarded. Creates the private switch
    if it does not exist.

.PARAMETER VMName
    VMs to prepare (for example HV01, HV02).

.PARAMETER SwitchName
    Outer virtual switch. Default LAB-TRUNK (private).

.PARAMETER AllowedVlan
    VLANs allowed on the trunk. Default 10,100,120.

.PARAMETER MemoryGB
    Static memory per nested host.

.EXAMPLE
    .\Initialize-NestedHyperVHost.ps1 -VMName HV01,HV02 -MemoryGB 10 -WhatIf

.NOTES
    Lab: win-lab-04-04-hyperv-vswitch-replica. Static review only.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][ValidateCount(1, 8)][string[]]$VMName,
    [ValidateNotNullOrEmpty()][string]$SwitchName = 'LAB-TRUNK',
    [ValidateRange(1, 4094)][int[]]$AllowedVlan = @(10, 100, 120),
    [ValidateRange(4, 128)][int]$MemoryGB = 10
)

$ErrorActionPreference = 'Stop'

if (-not (Get-VMSwitch -Name $SwitchName -ErrorAction SilentlyContinue)) {
    if ($PSCmdlet.ShouldProcess($SwitchName, 'Create private virtual switch')) {
        New-VMSwitch -Name $SwitchName -SwitchType Private | Out-Null
    }
}

foreach ($name in $VMName) {
    $vm = Get-VM -Name $name
    if ($vm.State -ne 'Off') { Write-Warning "$name is $($vm.State); shut it down first."; continue }

    if ($PSCmdlet.ShouldProcess($name, "Expose virtualization extensions, static memory $MemoryGB GB")) {
        Set-VMProcessor -VMName $name -ExposeVirtualizationExtensions $true
        Set-VMMemory -VMName $name -DynamicMemoryEnabled $false -StartupBytes ([int64]$MemoryGB * 1GB)
    }

    $nic = Get-VMNetworkAdapter -VMName $name | Select-Object -First 1
    if ($PSCmdlet.ShouldProcess("$name/$($nic.Name)", "Connect to $SwitchName, trunk $($AllowedVlan -join ','), MAC spoofing On")) {
        Connect-VMNetworkAdapter -VMNetworkAdapter $nic -SwitchName $SwitchName
        Set-VMNetworkAdapterVlan -VMNetworkAdapter $nic -Trunk -AllowedVlanIdList ($AllowedVlan -join ',') -NativeVlanId 0
        Set-VMNetworkAdapter -VMNetworkAdapter $nic -MacAddressSpoofing On -DeviceNaming On
    }
}

Get-VM -Name $VMName | ForEach-Object {
    [pscustomobject]@{
        VM         = $_.Name
        Nested     = (Get-VMProcessor -VMName $_.Name).ExposeVirtualizationExtensions
        MemoryGB   = $_.MemoryStartup / 1GB
        Trunk      = (Get-VMNetworkAdapterVlan -VMName $_.Name | Select-Object -First 1).AllowedVlanIdListString
        MacSpoofing = (Get-VMNetworkAdapter -VMName $_.Name | Select-Object -First 1).MacAddressSpoofing
    }
} | Format-Table -AutoSize
