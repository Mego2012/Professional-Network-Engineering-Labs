#Requires -Version 5.1
#Requires -RunAsAdministrator
#Requires -Modules DnsServer
<#
.SYNOPSIS
    Delegates branch.corp.example.com to SRV-DNS02 and integrates the edge DNS server on DC01.

.DESCRIPTION
    Run on DC01 (Domain Admin). Creates:
      - the host (glue) record srv-dns02.corp.example.com in the AD-integrated parent zone;
      - the delegation branch.corp.example.com -> srv-dns02.corp.example.com;
      - a forest-replicated conditional forwarder for portal.example.net -> the edge server;
      - (unless -SkipSecondary) a file-backed secondary zone for the child, pulled from the edge server.
    Run once with -SkipSecondary to observe the referral, then again without it.

.PARAMETER ChildServer
    Internal IPv4 address of SRV-DNS02 (default 10.0.100.13).

.PARAMETER ParentZone
    AD-integrated parent zone (default corp.example.com).

.PARAMETER SkipSecondary
    Do not create the secondary zone (lets you test the delegation first).

.EXAMPLE
    .\Set-CorpDnsDelegation.ps1 -ChildServer 10.0.100.13 -SkipSecondary -WhatIf

.NOTES
    Lab: win-lab-03-01-02-dns-split-brain-delegation. Static review only - not executed on an emulator.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ipaddress]$ChildServer = '10.0.100.13',
    [ValidatePattern('^[a-z0-9.-]+$')]
    [string]$ParentZone = 'corp.example.com',
    [switch]$SkipSecondary
)

$ErrorActionPreference = 'Stop'
$ip = $ChildServer.IPAddressToString
$childLabel = 'branch'
$childZone = "$childLabel.$ParentZone"
$nsFqdn = "srv-dns02.$ParentZone"

if (-not (Get-DnsServerResourceRecord -ZoneName $ParentZone -Name 'srv-dns02' -RRType A -ErrorAction SilentlyContinue)) {
    if ($PSCmdlet.ShouldProcess("$nsFqdn", "Add A record $ip")) {
        Add-DnsServerResourceRecordA -ZoneName $ParentZone -Name 'srv-dns02' -IPv4Address $ip
    }
}

if (-not (Get-DnsServerZoneDelegation -Name $ParentZone -ChildZoneName $childLabel -ErrorAction SilentlyContinue)) {
    if ($PSCmdlet.ShouldProcess($childZone, "Delegate to $nsFqdn ($ip)")) {
        Add-DnsServerZoneDelegation -Name $ParentZone -ChildZoneName $childLabel -NameServer $nsFqdn -IPAddress $ip
    }
}

if (-not (Get-DnsServerZone -Name 'portal.example.net' -ErrorAction SilentlyContinue)) {
    if ($PSCmdlet.ShouldProcess('portal.example.net', "Conditional forwarder to $ip (Forest scope)")) {
        Add-DnsServerConditionalForwarderZone -Name 'portal.example.net' -MasterServers $ip -ReplicationScope Forest
    }
}

if (-not $SkipSecondary -and -not (Get-DnsServerZone -Name $childZone -ErrorAction SilentlyContinue)) {
    if ($PSCmdlet.ShouldProcess($childZone, "Create secondary zone from $ip")) {
        Add-DnsServerSecondaryZone -Name $childZone -ZoneFile "$childZone.dns" -MasterServers $ip
        Start-DnsServerZoneTransfer -Name $childZone -FullTransfer
    }
}

Get-DnsServerZoneDelegation -Name $ParentZone -ChildZoneName $childLabel |
    Format-Table ChildZoneName, NameServer, IPAddress -AutoSize
