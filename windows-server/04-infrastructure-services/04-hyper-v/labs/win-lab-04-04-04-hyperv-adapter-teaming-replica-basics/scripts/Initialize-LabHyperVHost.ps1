#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Prepares HV01 or HV02 for lab 04-04-04: Hyper-V role, a two-member SET switch, host vNIC address, live migration
    with Kerberos and the Hyper-V Replica listener (HTTP/Kerberos).

.DESCRIPTION
    Run twice: the first run installs Hyper-V and restarts; the second run builds the switch and settings.
    Idempotent: existing objects are left as they are. Supports -WhatIf.

.EXAMPLE
    .\Initialize-LabHyperVHost.ps1 -HostAddress 10.0.100.61 -WhatIf

.NOTES
    Lab: win-lab-04-04-04-hyperv-adapter-teaming-replica-basics. Static review only - not executed by the authors.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][ValidatePattern('^10\.0\.100\.\d{1,3}$')][string]$HostAddress,
    [string[]]$TeamMembers = @('Ethernet', 'Ethernet 2'),
    [string]$SwitchName = 'SET-LAB',
    [string]$VmRoot = 'D:\Hyper-V',
    [string]$DnsServer = '10.0.100.10',
    [string]$ReplicaStorage = 'D:\Hyper-V\Replica'
)

$ErrorActionPreference = 'Stop'

if ((Get-WindowsFeature -Name Hyper-V).InstallState -ne 'Installed') {
    if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Install Hyper-V and restart')) {
        Install-WindowsFeature -Name Hyper-V -IncludeManagementTools -Restart
    }
    return
}

if (-not (Get-VMSwitch -Name $SwitchName -ErrorAction SilentlyContinue)) {
    if ($PSCmdlet.ShouldProcess($SwitchName, 'Create SET switch')) {
        New-VMSwitch -Name $SwitchName -NetAdapterName $TeamMembers -EnableEmbeddedTeaming $true -AllowManagementOS $true | Out-Null
        Set-VMSwitchTeam -Name $SwitchName -LoadBalancingAlgorithm HyperVPort
    }
}

$alias = "vEthernet ($SwitchName)"
if ($PSCmdlet.ShouldProcess($alias, "Address $HostAddress/24, DNS $DnsServer")) {
    if (-not (Get-NetIPAddress -InterfaceAlias $alias -IPAddress $HostAddress -ErrorAction SilentlyContinue)) {
        Set-NetIPInterface -InterfaceAlias $alias -Dhcp Disabled
        New-NetIPAddress -InterfaceAlias $alias -IPAddress $HostAddress -PrefixLength 24 | Out-Null
    }
    Set-DnsClientServerAddress -InterfaceAlias $alias -ServerAddresses $DnsServer
}

if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Default paths, live migration (Kerberos), Replica listener')) {
    New-Item -ItemType Directory -Path $VmRoot, $ReplicaStorage -Force | Out-Null
    Set-VMHost -VirtualMachinePath $VmRoot -VirtualHardDiskPath (Join-Path $VmRoot 'VHDs')
    Enable-VMMigration
    Set-VMHost -VirtualMachineMigrationAuthenticationType Kerberos -VirtualMachineMigrationPerformanceOption Compression `
        -UseAnyNetworkForMigration $false -MaximumVirtualMachineMigrations 2
    Get-VMMigrationNetwork | Remove-VMMigrationNetwork -ErrorAction SilentlyContinue
    Add-VMMigrationNetwork 10.0.100.0/24
    Set-VMReplicationServer -ReplicationEnabled $true -AllowedAuthenticationType Kerberos -KerberosAuthenticationPort 80 `
        -ReplicationAllowedFromAnyServer $true -DefaultStorageLocation $ReplicaStorage
    Enable-NetFirewallRule -DisplayName 'Hyper-V Replica HTTP Listener (TCP-In)'
}

Get-VMSwitchTeam -Name $SwitchName | Format-List Name, Members, TeamingMode, LoadBalancingAlgorithm
Get-VMHost | Format-List VirtualMachineMigrationEnabled, VirtualMachineMigrationAuthenticationType
Get-VMReplicationServer | Format-List ReplicationEnabled, AllowedAuthenticationType, DefaultStorageLocation
