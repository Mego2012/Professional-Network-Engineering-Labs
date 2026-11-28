#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Configures SRV-DNS01 (workgroup DNS server) for lab win-lab-03-01-dns-zones-dnssec.

.DESCRIPTION
    Installs the DNS Server role if needed, creates the simulated partner zone
    partner.example.org as a file-backed primary, and creates a secondary zone
    for lab.example.net that pulls from the primary server. The secondary stays
    "not loaded" until the primary allows the transfer.

.PARAMETER PrimaryServer
    IPv4 address of the master for lab.example.net (DC01).

.PARAMETER PartnerZone
    Name of the simulated partner zone. Default partner.example.org.

.EXAMPLE
    .\Initialize-DnsLabSecondary.ps1 -PrimaryServer 10.0.100.10 -WhatIf

.NOTES
    Lab: win-lab-03-01-dns-zones-dnssec. Static review only.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ipaddress]$PrimaryServer,

    [ValidatePattern('^[a-z0-9.-]+$')]
    [string]$PartnerZone = 'partner.example.org'
)

$ErrorActionPreference = 'Stop'
$labZone = 'lab.example.net'

if (-not (Get-WindowsFeature -Name DNS).Installed) {
    if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Install DNS Server role')) {
        Install-WindowsFeature -Name DNS -IncludeManagementTools | Out-Null
    }
}
Import-Module DnsServer

# Simulated partner zone
if (-not (Get-DnsServerZone -Name $PartnerZone -ErrorAction SilentlyContinue)) {
    if ($PSCmdlet.ShouldProcess($PartnerZone, 'Create file-backed primary zone')) {
        Add-DnsServerPrimaryZone -Name $PartnerZone -ZoneFile "$PartnerZone.dns" -DynamicUpdate None
    }
}
foreach ($rec in @(@{ Name = 'app'; IP = '10.0.100.80' }, @{ Name = 'portal'; IP = '10.0.100.81' })) {
    if (-not (Get-DnsServerResourceRecord -ZoneName $PartnerZone -Name $rec.Name -RRType A -ErrorAction SilentlyContinue)) {
        if ($PSCmdlet.ShouldProcess("$($rec.Name).$PartnerZone", "Add A $($rec.IP)")) {
            Add-DnsServerResourceRecordA -ZoneName $PartnerZone -Name $rec.Name -IPv4Address $rec.IP
        }
    }
}

# Secondary zone for lab.example.net
if (-not (Get-DnsServerZone -Name $labZone -ErrorAction SilentlyContinue)) {
    if ($PSCmdlet.ShouldProcess($labZone, "Create secondary zone from $PrimaryServer")) {
        Add-DnsServerSecondaryZone -Name $labZone -ZoneFile "$labZone.dns" -MasterServers $PrimaryServer.IPAddressToString
    }
}

# This server does no recursion for the Internet in the lab
if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Disable recursion (authoritative-only server)')) {
    Set-DnsServerRecursion -Enable $false
}

Get-DnsServerZone | Where-Object { -not $_.IsAutoCreated } |
    Select-Object ZoneName, ZoneType, IsPaused, IsShutdown | Format-Table -AutoSize
