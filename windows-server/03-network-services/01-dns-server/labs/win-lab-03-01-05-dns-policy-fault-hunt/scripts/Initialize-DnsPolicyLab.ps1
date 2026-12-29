#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Healthy baseline for lab 03-01-05 on SRV-DNS02 (workgroup, 10.0.100.13): client subnets, zone scopes, query
    resolution policies (subnet-aware answers, block list), recursion scopes and response rate limiting.

.DESCRIPTION
    Idempotent: existing objects with the same names are removed and recreated.
    Zones: app.example.com (scopes HQScope, BranchScope), example.net (partner records).
    Client subnets: HQ 10.0.100.0/25, BRANCH 10.0.100.128/25.

.EXAMPLE
    .\Initialize-DnsPolicyLab.ps1 -WhatIf

.NOTES
    Lab: win-lab-03-01-05-dns-policy-fault-hunt. Static review only - not executed by the authors.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$ServerIp = '10.0.100.13',
    [string]$Forwarder = '10.0.100.10'
)

$ErrorActionPreference = 'Stop'

if (-not $PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Build DNS policy baseline')) { return }

if ((Get-WindowsFeature DNS).InstallState -ne 'Installed') { Install-WindowsFeature DNS -IncludeManagementTools | Out-Null }

# Clean previous runs
Get-DnsServerQueryResolutionPolicy -ErrorAction SilentlyContinue | Remove-DnsServerQueryResolutionPolicy -Force
foreach ($z in 'app.example.com', 'example.net') {
    Get-DnsServerQueryResolutionPolicy -ZoneName $z -ErrorAction SilentlyContinue | Remove-DnsServerQueryResolutionPolicy -ZoneName $z -Force
    if (Get-DnsServerZone -Name $z -ErrorAction SilentlyContinue) { Remove-DnsServerZone -Name $z -Force }
}
Get-DnsServerClientSubnet -ErrorAction SilentlyContinue | Remove-DnsServerClientSubnet -Force
Get-DnsServerRecursionScope | Where-Object Name -ne '.' | Remove-DnsServerRecursionScope -Force

# Subnets
Add-DnsServerClientSubnet -Name HQ -IPv4Subnet 10.0.100.0/25
Add-DnsServerClientSubnet -Name BRANCH -IPv4Subnet 10.0.100.128/25

# app.example.com with per-site answers
Add-DnsServerPrimaryZone -Name app.example.com -ZoneFile app.example.com.dns
Add-DnsServerResourceRecordA -ZoneName app.example.com -Name www -IPv4Address 10.0.100.20
foreach ($s in @(@{ n = 'HQScope'; ip = '10.0.100.21' }, @{ n = 'BranchScope'; ip = '10.0.100.22' })) {
    Add-DnsServerZoneScope -ZoneName app.example.com -Name $s.n
    Add-DnsServerResourceRecordA -ZoneName app.example.com -ZoneScope $s.n -Name www -IPv4Address $s.ip
}
Add-DnsServerQueryResolutionPolicy -Name HQToHQ -Action ALLOW -ClientSubnet 'EQ,HQ' -ZoneScope 'HQScope,1' -ZoneName app.example.com -ProcessingOrder 1
Add-DnsServerQueryResolutionPolicy -Name BranchToBranch -Action ALLOW -ClientSubnet 'EQ,BRANCH' -ZoneScope 'BranchScope,1' -ZoneName app.example.com -ProcessingOrder 2

# example.net: partner portal (must resolve) and an advertising domain (must be blocked)
Add-DnsServerPrimaryZone -Name example.net -ZoneFile example.net.dns
Add-DnsServerResourceRecordA -ZoneName example.net -Name partner -IPv4Address 10.0.100.30
Add-DnsServerResourceRecordA -ZoneName example.net -Name 'tracker.ads' -IPv4Address 10.0.100.31
Add-DnsServerQueryResolutionPolicy -Name BlockAds -Action IGNORE -FQDN 'EQ,*.ads.example.net' -ProcessingOrder 1

# Recursion: off by default, on only for queries received on the internal interface address
Add-DnsServerForwarder -IPAddress $Forwarder -ErrorAction SilentlyContinue
Set-DnsServerRecursionScope -Name . -EnableRecursion $false
Add-DnsServerRecursionScope -Name InternalRecursion -EnableRecursion $true -Forwarder $Forwarder
Add-DnsServerQueryResolutionPolicy -Name RecursionInternal -Action ALLOW -ApplyOnRecursion -RecursionScope InternalRecursion `
    -ServerInterfaceIP "EQ,$ServerIp" -ProcessingOrder 2

# Response rate limiting with sane values, lab clients exempt
Set-DnsServerResponseRateLimiting -Mode Enable -ResponsesPerSec 10 -ErrorsPerSec 10 -WindowInSec 5 -LeakRate 3 -TruncateRate 2 -Force
Get-DnsServerResponseRateLimitingExceptionlist -ErrorAction SilentlyContinue | Remove-DnsServerResponseRateLimitingExceptionlist -Force
Add-DnsServerResponseRateLimitingExceptionlist -Name LabClients -ClientSubnet 'EQ,HQ,BRANCH'

Get-DnsServerQueryResolutionPolicy | Format-Table Name, Action, ProcessingOrder, IsEnabled
Get-DnsServerQueryResolutionPolicy -ZoneName app.example.com | Format-Table Name, Action, ProcessingOrder, IsEnabled
