#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Prepares the nested Hyper-V host HV01: role, default paths, Enhanced Session policy and three switch types.

.DESCRIPTION
    Run inside HV01 (a VM on LABHOST with exposed virtualization extensions).
    First run installs Hyper-V and restarts (unless -NoRestart). Second run:
      - sets default VM and VHD paths
      - enables the Enhanced Session Mode host policy
      - creates switch 'LAB-EXT' (External, bound to the guest NIC, shared with the management OS)
      - creates switch 'LAB-INT' (Internal) and assigns 10.0.150.1/24 to its host vNIC
      - creates switch 'LAB-PRIV' (Private)

.PARAMETER PhysicalAdapter
    HV01 NIC used for the external switch. Default Ethernet.

.PARAMETER VmRoot
    Default folder for VM configuration and VHDX files. Default D:\Hyper-V.

.PARAMETER NoRestart
    Do not restart automatically after installing Hyper-V.

.EXAMPLE
    .\Set-LabHyperVHostBasics.ps1 -PhysicalAdapter Ethernet -VmRoot D:\Hyper-V -WhatIf

.NOTES
    Lab: win-lab-04-04-02-hyperv-vm-management-basics. Creating LAB-EXT briefly interrupts HV01's network
    (the IP moves to vEthernet (LAB-EXT)) - run it from the VM console. Static review only - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateNotNullOrEmpty()][string]$PhysicalAdapter = 'Ethernet',
    [ValidatePattern('^[A-Za-z]:\\')][string]$VmRoot = 'D:\Hyper-V',
    [switch]$NoRestart
)

$ErrorActionPreference = 'Stop'

if (-not (Get-WindowsFeature -Name Hyper-V).Installed) {
    if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Install Hyper-V role and management tools')) {
        Install-WindowsFeature -Name Hyper-V -IncludeManagementTools -Restart:(-not $NoRestart) | Out-Null
        Write-Warning 'Hyper-V installed. Restart (if not automatic) and run the script again.'
    }
    return
}

foreach ($sub in 'VMs', 'VHDs') {
    $p = Join-Path $VmRoot $sub
    if (-not (Test-Path $p) -and $PSCmdlet.ShouldProcess($p, 'Create folder')) { New-Item -Path $p -ItemType Directory | Out-Null }
}
if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Set default paths and enable Enhanced Session Mode policy')) {
    Set-VMHost -VirtualMachinePath (Join-Path $VmRoot 'VMs') -VirtualHardDiskPath (Join-Path $VmRoot 'VHDs') `
        -EnableEnhancedSessionMode $true
}

if (-not (Get-VMSwitch -Name LAB-EXT -ErrorAction SilentlyContinue) -and
    $PSCmdlet.ShouldProcess($PhysicalAdapter, 'Create External switch LAB-EXT (management OS shares the NIC)')) {
    New-VMSwitch -Name LAB-EXT -NetAdapterName $PhysicalAdapter -AllowManagementOS $true | Out-Null
}
if (-not (Get-VMSwitch -Name LAB-INT -ErrorAction SilentlyContinue) -and
    $PSCmdlet.ShouldProcess('LAB-INT', 'Create Internal switch and host IP 10.0.150.1/24')) {
    New-VMSwitch -Name LAB-INT -SwitchType Internal | Out-Null
    New-NetIPAddress -InterfaceAlias 'vEthernet (LAB-INT)' -IPAddress 10.0.150.1 -PrefixLength 24 | Out-Null
}
if (-not (Get-VMSwitch -Name LAB-PRIV -ErrorAction SilentlyContinue) -and
    $PSCmdlet.ShouldProcess('LAB-PRIV', 'Create Private switch')) {
    New-VMSwitch -Name LAB-PRIV -SwitchType Private | Out-Null
}

Get-VMSwitch | Format-Table Name, SwitchType, NetAdapterInterfaceDescription, AllowManagementOS
Get-VMHost | Format-List VirtualMachinePath, VirtualHardDiskPath, EnableEnhancedSessionMode
