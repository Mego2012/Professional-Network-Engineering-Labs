<#
.SYNOPSIS
    Samples the TCP connections of a managed device while a KES update task runs and summarises
    which update source it actually used: the Administration Server, a distribution point or
    Kaspersky update servers on the Internet.

.DESCRIPTION
    Read-only. Every second for -DurationSeconds the script records established TCP connections
    owned by Kaspersky processes (Network Agent and KES; process names are parameters because they
    differ between versions) and counts samples per remote address and port. Start the KES update
    task in KSC right after starting the script.
    Remote addresses are classified as:
      * AdministrationServer - equals -ServerAddress
      * DistributionPoint    - in -DistributionPointAddress
      * Internet/other       - anything else outside RFC 1918
      * Internal/other       - other private addresses

.EXAMPLE
    .\Watch-KesUpdateSourceConnection.ps1 -DurationSeconds 180 -DistributionPointAddress 10.1.10.51

.NOTES
    Lab: ksc-lab-05-02-branch-distribution-points-and-app-inventory. Validation status: static review.
    The default process names (klnagent, avp) are those of Network Agent and KES for Windows.
#>
[CmdletBinding()]
param(
    [ValidateRange(10, 3600)]
    [int]$DurationSeconds = 120,
    [string]$ServerAddress = '10.0.100.20',
    [string[]]$DistributionPointAddress = @('10.1.10.51'),
    [string[]]$ProcessName = @('klnagent', 'avp')
)

$ErrorActionPreference = 'Stop'

function Get-Class([string]$Ip) {
    if ($Ip -eq $ServerAddress) { return 'AdministrationServer' }
    if ($Ip -in $DistributionPointAddress) { return 'DistributionPoint' }
    if ($Ip -match '^(10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.|127\.)') { return 'Internal/other' }
    return 'Internet/other'
}

$samples = @{}
$end = (Get-Date).AddSeconds($DurationSeconds)
Write-Output "Sampling for $DurationSeconds s - start the KES update task now."
while ((Get-Date) -lt $end) {
    $pids = (Get-Process -Name $ProcessName -ErrorAction SilentlyContinue).Id
    if ($pids) {
        Get-NetTCPConnection -State Established -ErrorAction SilentlyContinue |
            Where-Object { $_.OwningProcess -in $pids } |
            ForEach-Object {
                $key = '{0}:{1}' -f $_.RemoteAddress, $_.RemotePort
                $samples[$key] = 1 + [int]$samples[$key]
            }
    }
    Start-Sleep -Seconds 1
}

$samples.GetEnumerator() | ForEach-Object {
    $ip, $port = $_.Key -split ':(?=\d+$)'
    [pscustomobject]@{
        RemoteAddress = $ip
        RemotePort    = [int]$port
        Class         = Get-Class $ip
        Samples       = $_.Value
    }
} | Sort-Object -Property Samples -Descending
