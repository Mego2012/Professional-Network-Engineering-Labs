<#
.SYNOPSIS
    Measures Internet reachability and path during an edge failover test
    (project 06-bgp-multihomed-enterprise).

.DESCRIPTION
    Run on MGMT-WS01 (10.0.99.10) or PC1 while you fail ISP1, HQ-R1 or the ISP1
    upstream (see README section 9). Every interval the script sends one ICMP
    echo to each target and records success and round-trip time. Optionally it
    runs a traceroute at the start and the end so the change of egress router
    (10.255.0.1 = HQ-R1, 10.255.0.5 = HQ-R2) is visible.

    Results are written as CSV so the learner can record the outage duration in
    the test plan (README section 11). The script only reads network state; it
    changes nothing, so -WhatIf is accepted but only affects the CSV write.

    Static review only - not executed on an emulator.

.PARAMETER Target
    Addresses to probe. Default: Internet test host 192.0.2.1 and the SLA beacon.

.PARAMETER DurationSeconds
    Total test duration.

.PARAMETER IntervalMilliseconds
    Gap between probe rounds.

.PARAMETER OutputPath
    CSV file for the results.

.EXAMPLE
    .\Test-InternetEdgeFailover.ps1 -DurationSeconds 180 -Traceroute -Verbose

.EXAMPLE
    .\Test-InternetEdgeFailover.ps1 -Target 192.0.2.1 -OutputPath C:\Temp\t06-03.csv
#>
#Requires -Version 5.1
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [ValidateNotNullOrEmpty()]
    [string[]]$Target = @('192.0.2.1', '192.0.2.254'),

    [ValidateRange(10, 3600)]
    [int]$DurationSeconds = 120,

    [ValidateRange(200, 10000)]
    [int]$IntervalMilliseconds = 1000,

    [ValidateNotNullOrEmpty()]
    [string]$OutputPath = (Join-Path -Path $env:TEMP -ChildPath 'edge-failover.csv'),

    [switch]$Traceroute
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Get-EgressHop {
    [CmdletBinding()]
    param([Parameter(Mandatory = $true)][string]$Destination)
    # Hop 2 from a user VLAN is the edge router's LAN address (hop 1 = HQ-CSW1).
    $result = Test-NetConnection -ComputerName $Destination -TraceRoute -Hops 4 -WarningAction SilentlyContinue
    $hops = @($result.TraceRoute)
    if ($hops.Count -ge 2) { return $hops[1] }
    return 'unknown'
}

if ($Traceroute) {
    $startHop = Get-EgressHop -Destination $Target[0]
    Write-Verbose "Egress hop at start: $startHop"
}

$ping = New-Object -TypeName System.Net.NetworkInformation.Ping
$records = New-Object -TypeName System.Collections.Generic.List[object]
$deadline = (Get-Date).AddSeconds($DurationSeconds)

while ((Get-Date) -lt $deadline) {
    foreach ($t in $Target) {
        $reply = $null
        try { $reply = $ping.Send($t, 900) } catch { $reply = $null }
        $ok = ($null -ne $reply) -and ($reply.Status -eq 'Success')
        $records.Add([pscustomobject]@{
                Time   = (Get-Date).ToString('HH:mm:ss.fff')
                Target = $t
                Result = if ($ok) { 'OK' } else { 'LOST' }
                RttMs  = if ($ok) { $reply.RoundtripTime } else { $null }
            })
    }
    Start-Sleep -Milliseconds $IntervalMilliseconds
}

foreach ($t in $Target) {
    $lost = @($records | Where-Object { $_.Target -eq $t -and $_.Result -eq 'LOST' }).Count
    $estimate = [math]::Round($lost * $IntervalMilliseconds / 1000, 1)
    Write-Output ("{0}: {1} probes lost (about {2} s of outage)" -f $t, $lost, $estimate)
}

if ($Traceroute) {
    $endHop = Get-EgressHop -Destination $Target[0]
    Write-Output ("Egress hop changed from {0} to {1}" -f $startHop, $endHop)
}

if ($PSCmdlet.ShouldProcess($OutputPath, 'Write CSV results')) {
    $records | Export-Csv -Path $OutputPath -NoTypeInformation
    Write-Output "Results written to $OutputPath"
}
