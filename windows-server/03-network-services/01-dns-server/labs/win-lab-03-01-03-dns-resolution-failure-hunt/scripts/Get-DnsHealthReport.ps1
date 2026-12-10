#Requires -Version 5.1
<#
.SYNOPSIS
    Read-only DNS query matrix (names x servers) plus optional local server configuration dump.

.DESCRIPTION
    For every test name, queries every listed DNS server directly (Resolve-DnsName -Server -DnsOnly)
    and once through the local client resolver (Server = 'Client'), and compares the answer with the
    known-good value. With -IncludeLocalConfig (run on a DNS server) it also prints forwarders,
    conditional forwarders, aging, scavenging and trust anchors.

.PARAMETER Servers
    DNS servers to query (default 10.0.100.10, 10.0.100.11, 10.0.100.12).

.PARAMETER IncludeLocalConfig
    Also dump the local DNS Server configuration (requires the DnsServer module).

.EXAMPLE
    .\Get-DnsHealthReport.ps1 | Format-Table -AutoSize

.EXAMPLE
    .\Get-DnsHealthReport.ps1 -IncludeLocalConfig

.NOTES
    Lab: win-lab-03-01-03-dns-resolution-failure-hunt. Static review only - not executed on an emulator.
#>
[CmdletBinding()]
param(
    [ipaddress[]]$Servers = @('10.0.100.10', '10.0.100.11', '10.0.100.12'),
    [switch]$IncludeLocalConfig
)

$tests = [ordered]@{
    'app01.corp.example.com'    = '10.0.100.70'
    'intranet.corp.example.com' = '10.0.100.40'
    'app.partner.example.org'   = '10.0.100.80'
    'www.secure.example.net'    = '10.0.100.90'
    'www.example.org'           = 'any'
}

function Test-LabName {
    param([string]$Name, [string]$Expected, [string]$Server)
    $p = @{ Name = $Name; Type = 'A'; ErrorAction = 'Stop'; QuickTimeout = $true }
    if ($Server -ne 'Client') { $p.Server = $Server; $p.DnsOnly = $true }
    try {
        $ips = @(Resolve-DnsName @p | Where-Object Type -eq 'A' | Select-Object -ExpandProperty IPAddress | Sort-Object)
        $answer = $ips -join ','
        $status = if ($Expected -eq 'any' -or $answer -eq $Expected) { 'OK' } else { 'WRONG' }
    }
    catch {
        $answer = "($($_.CategoryInfo.Reason): $($_.Exception.Message.Split([Environment]::NewLine)[0]))"
        $status = if ($Expected -eq 'any' -and $_.Exception.Message -match 'does not exist') { 'OK' } else { 'FAIL' }
    }
    [pscustomobject]@{ Server = $Server; Name = $Name; Expected = $Expected; Answer = $answer; Status = $status }
}

$targets = @($Servers | ForEach-Object IPAddressToString) + 'Client'
foreach ($s in $targets) {
    foreach ($n in $tests.Keys) { Test-LabName -Name $n -Expected $tests[$n] -Server $s }
}

if ($IncludeLocalConfig) {
    Import-Module DnsServer
    Write-Host "`n--- Local DNS server configuration on $env:COMPUTERNAME ---"
    Get-DnsServerForwarder | Format-List IPAddress, UseRootHint, Timeout
    Get-DnsServerZone | Where-Object ZoneType -eq 'Forwarder' | Format-Table ZoneName, IsDsIntegrated, ReplicationScope, MasterServers -AutoSize
    Get-DnsServerZoneAging -Name 'corp.example.com' -ErrorAction SilentlyContinue | Format-List ZoneName, AgingEnabled, ScavengeServers
    Get-DnsServerScavenging | Format-List ScavengingState, ScavengingInterval, LastScavengeTime
    Get-DnsServerTrustAnchor -Name 'secure.example.net' -ErrorAction SilentlyContinue | Format-Table -AutoSize
}
