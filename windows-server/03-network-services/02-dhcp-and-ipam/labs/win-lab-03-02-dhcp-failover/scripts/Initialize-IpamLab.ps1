#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Installs and provisions IPAM (GPO-based) on SRV-IPAM01.

.DESCRIPTION
    Installs the IPAM feature, provisions the IPAM server for automatic (GPO)
    provisioning, creates the IPAM GPOs in the domain, adds the domain for
    discovery, starts the ServerDiscovery task and marks the named servers as
    Managed so that they enter the GPO security filters.
    Must not be run on a domain controller (unsupported for IPAM).

.PARAMETER Domain
    AD domain to provision and discover.

.PARAMETER GpoPrefix
    Prefix for the IPAM GPOs (<prefix>_DHCP, <prefix>_DNS, <prefix>_DC_NPS).

.PARAMETER ManagedServer
    Server FQDNs to mark as Managed after discovery.

.EXAMPLE
    .\Initialize-IpamLab.ps1 -Domain corp.example.com -GpoPrefix IPAM -WhatIf

.NOTES
    Lab: win-lab-03-02-dhcp-failover. Requires Domain Admin for GPO creation.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^[a-z0-9.-]+$')]
    [string]$Domain,

    [ValidatePattern('^[A-Za-z0-9_-]{1,20}$')]
    [string]$GpoPrefix = 'IPAM',

    [string[]]$ManagedServer = @('srv-dhcp01.corp.example.com', 'srv-dhcp02.corp.example.com', 'dc01.corp.example.com')
)

$ErrorActionPreference = 'Stop'

$role = (Get-CimInstance -ClassName Win32_ComputerSystem).DomainRole
if ($role -ge 4) { throw 'IPAM cannot be installed on a domain controller.' }

if (-not (Get-WindowsFeature -Name IPAM).Installed) {
    if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Install IPAM feature')) {
        Install-WindowsFeature -Name IPAM -IncludeManagementTools | Out-Null
    }
}
Import-Module IpamServer

$fqdn = ([System.Net.Dns]::GetHostEntry($env:COMPUTERNAME)).HostName.ToLower()

if ($PSCmdlet.ShouldProcess($fqdn, "Provision IPAM server (Automatic, prefix $GpoPrefix, WID)")) {
    Invoke-IpamServerProvisioning -ProvisioningMethod Automatic -GpoPrefix $GpoPrefix -Force
}

if ($PSCmdlet.ShouldProcess($Domain, "Create GPOs ${GpoPrefix}_DHCP, ${GpoPrefix}_DNS, ${GpoPrefix}_DC_NPS")) {
    Invoke-IpamGpoProvisioning -Domain $Domain -GpoPrefixName $GpoPrefix -IpamServerFqdn $fqdn -Force
}

if (-not (Get-IpamDiscoveryDomain | Where-Object Name -eq $Domain)) {
    if ($PSCmdlet.ShouldProcess($Domain, 'Add discovery domain (DC, DNS, DHCP)')) {
        Add-IpamDiscoveryDomain -Name $Domain -DiscoverDc $true -DiscoverDns $true -DiscoverDhcp $true
    }
}

if ($PSCmdlet.ShouldProcess('Microsoft\Windows\IPAM\ServerDiscovery', 'Start discovery task')) {
    Start-ScheduledTask -TaskPath '\Microsoft\Windows\IPAM\' -TaskName 'ServerDiscovery'
    Write-Verbose 'Discovery runs asynchronously; re-run this script if servers are not yet listed.'
}

foreach ($server in $ManagedServer) {
    $inv = Get-IpamServerInventory -Name $server -ErrorAction SilentlyContinue
    if ($inv -and $inv.ManageabilityStatus -ne 'Managed') {
        if ($PSCmdlet.ShouldProcess($server, 'Set ManageabilityStatus Managed')) {
            Set-IpamServerInventory -Name $server -ManageabilityStatus Managed
        }
    }
    elseif (-not $inv) {
        Write-Warning "$server not discovered yet."
    }
}

Get-IpamServerInventory | Format-Table Name, ServerType, ManageabilityStatus -AutoSize
