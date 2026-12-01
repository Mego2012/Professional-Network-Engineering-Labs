<#
.SYNOPSIS
    Creates an AD-integrated, forest-replicated conditional forwarder to a partner forest.

.DESCRIPTION
    Implements Task 2 of lab win-lab-02-05-forest-trust-dns. Run on one DNS-hosting DC in
    EACH forest (DC01 for corp.example.com, LABDC01 for lab.example.net):
      * Tests that the partner DNS server answers for the partner zone (SOA query).
      * Creates (or updates the master servers of) a conditional forwarder zone stored
        in AD with -ReplicationScope Forest, so every DNS server on a DC in the local
        forest receives it.
      * Resolves the partner's DC locator SRV record to prove end-to-end resolution.

.PARAMETER ZoneName
    Partner DNS domain (lab.example.net from CORP, corp.example.com from LAB).

.PARAMETER MasterServer
    Partner DNS server IP address(es).

.PARAMETER ReplicationScope
    Forest (default) or Domain.

.EXAMPLE
    .\Add-LabConditionalForwarder.ps1 -ZoneName lab.example.net -MasterServer 10.0.100.30 -WhatIf

.EXAMPLE
    .\Add-LabConditionalForwarder.ps1 -ZoneName corp.example.com -MasterServer 10.0.100.10, 10.0.100.11

.NOTES
    Lab: win-lab-02-05-forest-trust-dns. Validation status: static review.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^([a-z0-9-]+\.)+[a-z]{2,}$')]
    [string]$ZoneName,

    [Parameter(Mandatory)]
    [ValidateScript({ [System.Net.IPAddress]::TryParse($_, [ref]$null) })]
    [string[]]$MasterServer,

    [ValidateSet('Forest', 'Domain')]
    [string]$ReplicationScope = 'Forest'
)

#Requires -Modules DnsServer
$ErrorActionPreference = 'Stop'

foreach ($m in $MasterServer) {
    try {
        Resolve-DnsName -Name $ZoneName -Type SOA -Server $m -DnsOnly -ErrorAction Stop | Out-Null
        Write-Verbose "$m answers for $ZoneName"
    }
    catch {
        Write-Warning "$m did not answer an SOA query for $ZoneName ($($_.Exception.Message)). Check IP/firewall (UDP/TCP 53)."
    }
}

$zone = Get-DnsServerZone -Name $ZoneName -ErrorAction SilentlyContinue
if (-not $zone) {
    if ($PSCmdlet.ShouldProcess($ZoneName, "Add conditional forwarder -> $($MasterServer -join ', ') (scope $ReplicationScope)")) {
        Add-DnsServerConditionalForwarderZone -Name $ZoneName -MasterServers $MasterServer -ReplicationScope $ReplicationScope
    }
}
elseif ($zone.ZoneType -ne 'Forwarder') {
    throw "$ZoneName already exists as a $($zone.ZoneType) zone on this server."
}
else {
    if (-not $zone.IsDsIntegrated) {
        Write-Warning "$ZoneName exists but is stored locally only - remove it and re-run so it replicates (Fault A)."
    }
    if ($PSCmdlet.ShouldProcess($ZoneName, "Set master servers $($MasterServer -join ', ')")) {
        Set-DnsServerConditionalForwarderZone -Name $ZoneName -MasterServers $MasterServer
    }
}

Get-DnsServerZone -Name $ZoneName -ErrorAction SilentlyContinue |
    Select-Object ZoneName, ZoneType, IsDsIntegrated, ReplicationScope, @{ Name = 'Masters'; Expression = { $_.MasterServers.IPAddressToString -join ',' } }
Resolve-DnsName -Name "_ldap._tcp.dc._msdcs.$ZoneName" -Type SRV -ErrorAction SilentlyContinue |
    Where-Object Type -eq 'SRV' | Select-Object Name, NameTarget, Port
