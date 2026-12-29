#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Injects the six faults of lab 03-01-05 on SRV-DNS02. Do not read before solving the lab.

.EXAMPLE
    .\Invoke-DnsPolicyFaults.ps1 -WhatIf

.NOTES
    Lab: win-lab-03-01-05-dns-policy-fault-hunt. Lab-owned server only. Static review only.
#>
[CmdletBinding(SupportsShouldProcess)]
param()

$ErrorActionPreference = 'Stop'

if ($PSCmdlet.ShouldProcess('BRANCH subnet', 'Fault 1')) {
    Set-DnsServerClientSubnet -Name BRANCH -Action REPLACE -IPv4Subnet 10.0.100.128/26
}
if ($PSCmdlet.ShouldProcess('app.example.com', 'Fault 2')) {
    Add-DnsServerQueryResolutionPolicy -Name AllSitesDefault -Action ALLOW -ClientSubnet 'EQ,HQ,BRANCH' -ZoneScope 'HQScope,1' `
        -ZoneName app.example.com -ProcessingOrder 1
}
if ($PSCmdlet.ShouldProcess('BranchScope', 'Fault 3')) {
    Remove-DnsServerResourceRecord -ZoneName app.example.com -ZoneScope BranchScope -Name www -RRType A -Force
}
if ($PSCmdlet.ShouldProcess('BlockAds', 'Fault 4')) {
    Set-DnsServerQueryResolutionPolicy -Name BlockAds -FQDN 'EQ,*.example.net' -Action REPLACE
}
if ($PSCmdlet.ShouldProcess('RecursionInternal', 'Fault 5')) {
    Set-DnsServerQueryResolutionPolicy -Name RecursionInternal -ServerInterfaceIP 'EQ,10.0.100.31' -Action REPLACE
}
if ($PSCmdlet.ShouldProcess('RRL', 'Fault 6')) {
    Get-DnsServerResponseRateLimitingExceptionlist | Remove-DnsServerResponseRateLimitingExceptionlist -Force
    Set-DnsServerResponseRateLimiting -ResponsesPerSec 1 -ErrorsPerSec 1 -LeakRate 0 -TruncateRate 0 -Force
}
Clear-DnsServerCache -Force
Write-Output 'Faults injected.'
