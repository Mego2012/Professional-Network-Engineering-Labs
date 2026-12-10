#Requires -Version 5.1
<#
.SYNOPSIS
    Verifies the internal view of lab 03-01-02 (split-brain, delegation, transfer, block policy).

.DESCRIPTION
    Read-only checks run from CL01 or DC01. Returns one object per check with Pass/Fail.
    The external view is tested from EXT01 with test-external-view.sh.

.PARAMETER CorpDnsServer
    Corporate DNS server used by clients (DC01, default 10.0.100.10).

.PARAMETER EdgeInternal
    Internal address of SRV-DNS02 (default 10.0.100.13).

.PARAMETER EdgeDmz
    DMZ address of SRV-DNS02 (default 203.0.113.53). Only used for information.

.EXAMPLE
    .\Test-SplitBrainDns.ps1 | Format-Table -AutoSize

.NOTES
    Lab: win-lab-03-01-02-dns-split-brain-delegation. Static review only - not executed on an emulator.
#>
[CmdletBinding()]
param(
    [ipaddress]$CorpDnsServer = '10.0.100.10',
    [ipaddress]$EdgeInternal = '10.0.100.13',
    [ipaddress]$EdgeDmz = '203.0.113.53'
)

$corp = $CorpDnsServer.IPAddressToString
$edge = $EdgeInternal.IPAddressToString

function New-Result {
    param([string]$Check, [bool]$Ok, [string]$Detail)
    [pscustomobject]@{ Check = $Check; Result = $(if ($Ok) { 'Pass' } else { 'Fail' }); Detail = $Detail }
}

function Get-FirstA {
    param([string]$Name, [string]$Server)
    try {
        (Resolve-DnsName -Name $Name -Type A -Server $Server -DnsOnly -ErrorAction Stop |
            Where-Object Type -eq 'A' | Select-Object -First 1).IPAddress
    }
    catch { $null }
}

$www = Get-FirstA -Name 'www.portal.example.net' -Server $corp
New-Result 'Internal view via DC01' ($www -eq '10.0.100.80') "www.portal.example.net -> $www"

$wwwEdge = Get-FirstA -Name 'www.portal.example.net' -Server $edge
New-Result 'Internal view on edge LAN NIC' ($wwwEdge -eq '10.0.100.80') "-> $wwwEdge"

$fs = Get-FirstA -Name 'fs01.branch.corp.example.com' -Server $corp
New-Result 'Child zone via DC01' ($fs -eq '10.1.100.40') "fs01.branch -> $fs"

try {
    $ref = Resolve-DnsName -Name 'fs01.branch.corp.example.com' -Server $edge -NoRecursion -DnsOnly -ErrorAction Stop
    New-Result 'Child zone authoritative on edge' ([bool]($ref | Where-Object Type -eq 'A')) 'answered without recursion'
}
catch { New-Result 'Child zone authoritative on edge' $false $_.Exception.Message }

try {
    $soaEdge = (Resolve-DnsName branch.corp.example.com -Type SOA -Server $edge -DnsOnly -ErrorAction Stop |
            Where-Object Type -eq 'SOA').SerialNumber
    $soaCorp = (Resolve-DnsName branch.corp.example.com -Type SOA -Server $corp -DnsOnly -ErrorAction Stop |
            Where-Object Type -eq 'SOA').SerialNumber
    New-Result 'Secondary serial current' ($soaEdge -eq $soaCorp) "edge $soaEdge / DC01 $soaCorp"
}
catch { New-Result 'Secondary serial current' $false $_.Exception.Message }

$blocked = Get-FirstA -Name 'test.malware.example' -Server $edge
New-Result 'Block policy drops query' (-not $blocked) "answer: $blocked"

Write-Verbose "External view ($($EdgeDmz.IPAddressToString)) must be tested from EXT01 with test-external-view.sh."
