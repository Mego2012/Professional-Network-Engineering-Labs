<#
.SYNOPSIS
    Probes one or more service endpoints every few seconds during a DR drill, logs every up/down transition and
    reports the measured outage (RTO) per endpoint.

.DESCRIPTION
    Runs on a client at the DR site (DC04 or VBRDR01 in lab 05-03). Each target is "name=host:port"; host may be a DNS
    name so that the measurement includes the DNS change made during failover. Probes use a TCP connect with a short
    timeout (no credentials). Every state change is written to -LogPath (CSV). Stop with Ctrl+C or -DurationMinutes;
    then run with -Report to summarise the CSV: first DOWN, first UP after it, outage minutes, RTO met or not.

.EXAMPLE
    .\Watch-ServiceAvailability.ps1 -Target 'APP01-RDP=app01.corp.example.com:3389','FS01-SMB=fs01.corp.example.com:445' -DurationMinutes 120
    .\Watch-ServiceAvailability.ps1 -Report -RtoMinutes 30

.NOTES
    Lab: vbr-lab-05-03-dr-drill-rpo-rto. Validation status: static review (not executed).
#>
[CmdletBinding(DefaultParameterSetName = 'Watch')]
param(
    [Parameter(Mandatory, ParameterSetName = 'Watch')]
    [ValidatePattern('^[A-Za-z0-9_-]+=[A-Za-z0-9.-]+:\d{1,5}$')]
    [string[]]$Target,
    [Parameter(ParameterSetName = 'Watch')]
    [ValidateRange(1, 60)]
    [int]$IntervalSeconds = 5,
    [Parameter(ParameterSetName = 'Watch')]
    [ValidateRange(1, 1440)]
    [int]$DurationMinutes = 180,
    [Parameter(Mandatory, ParameterSetName = 'Report')]
    [switch]$Report,
    [Parameter(ParameterSetName = 'Report')]
    [ValidateRange(1, 1440)]
    [int]$RtoMinutes = 30,
    [string]$LogPath = 'C:\Drill\05-03\availability.csv'
)

$ErrorActionPreference = 'Stop'

function Test-TcpPort {
    param([string]$HostName, [int]$Port, [int]$TimeoutMs = 2000)
    $client = New-Object System.Net.Sockets.TcpClient
    try {
        $task = $client.ConnectAsync($HostName, $Port)
        return ($task.Wait($TimeoutMs) -and $client.Connected)
    }
    catch { return $false }
    finally { $client.Dispose() }
}

if ($Report) {
    $rows = Import-Csv -Path $LogPath
    foreach ($group in ($rows | Group-Object Name)) {
        $events = $group.Group | Sort-Object { [datetime]$_.Time }
        $down = $events | Where-Object State -eq 'DOWN' | Select-Object -First 1
        $up = if ($down) { $events | Where-Object { $_.State -eq 'UP' -and [datetime]$_.Time -gt [datetime]$down.Time } | Select-Object -First 1 }
        $outage = if ($down -and $up) { [math]::Round(([datetime]$up.Time - [datetime]$down.Time).TotalMinutes, 1) } else { $null }
        [pscustomobject]@{
            Name          = $group.Name
            FirstDown     = if ($down) { $down.Time } else { 'never' }
            BackUp        = if ($up) { $up.Time } else { 'not yet' }
            Endpoint      = if ($up) { $up.Endpoint } else { $null }
            OutageMinutes = $outage
            RtoMet        = ($null -ne $outage) -and ($outage -le $RtoMinutes)
        }
    }
    return
}

$dir = Split-Path $LogPath -Parent
if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
if (-not (Test-Path $LogPath)) { 'Time,Name,Endpoint,State,ResolvedIp' | Set-Content -Path $LogPath -Encoding UTF8 }

$state = @{}
$end = (Get-Date).AddMinutes($DurationMinutes)
Write-Output "Probing $($Target.Count) endpoint(s) every $IntervalSeconds s until $end. Ctrl+C to stop."
while ((Get-Date) -lt $end) {
    foreach ($t in $Target) {
        $name, $endpoint = $t -split '=', 2
        $hostName, $port = $endpoint -split ':', 2
        $ip = try { ([System.Net.Dns]::GetHostAddresses($hostName) | Select-Object -First 1).IPAddressToString } catch { '' }
        $up = if ($ip) { Test-TcpPort -HostName $hostName -Port ([int]$port) } else { $false }
        $now = if ($up) { 'UP' } else { 'DOWN' }
        if ($state[$name] -ne $now) {
            $line = '{0:yyyy-MM-dd HH:mm:ss},{1},{2},{3},{4}' -f (Get-Date), $name, $endpoint, $now, $ip
            Add-Content -Path $LogPath -Value $line
            Write-Output $line
            $state[$name] = $now
        }
    }
    Start-Sleep -Seconds $IntervalSeconds
}
