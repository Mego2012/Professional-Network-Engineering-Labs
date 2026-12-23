<#
.SYNOPSIS
    Measures how long alerts take from the triggering event to the mailbox of the lab SMTP relay.

.DESCRIPTION
    Lab 06-02. Two actions:
      -Action Mark    records a trigger event (name and time) in -TimelinePath, e.g. "RepoFull" right before you
                      fill the repository, or "JobFailed" when you break a job.
      -Action Report  reads the .eml files dropped by the lab SMTP relay (IIS SMTP drop folder on MON01 by default),
                      takes Date and Subject headers, and for every marked event finds the first message whose
                      subject contains -SubjectMatch for that event and arrived after it. Prints latency in minutes
                      and whether it is within -TargetMinutes.
    Read-only on mail files. No credentials, no mailbox access.

.EXAMPLE
    .\Measure-AlertLatency.ps1 -Action Mark -Event JobFailed
    .\Measure-AlertLatency.ps1 -Action Report -SubjectMatch @{ JobFailed = 'Failed'; RepoFull = 'free space' } -TargetMinutes 10

.NOTES
    Validation status: static review (not executed). Subject texts of Veeam ONE and VBR notifications differ between
    versions - look at one real message first and set -SubjectMatch accordingly.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidateSet('Mark', 'Report')]
    [string]$Action,
    [ValidatePattern('^[A-Za-z0-9_-]+$')]
    [string]$Event,
    [hashtable]$SubjectMatch = @{},
    [string]$DropFolder = 'C:\inetpub\mailroot\Drop',
    [string]$TimelinePath = 'C:\Drill\06-02\alert-timeline.csv',
    [ValidateRange(1, 1440)]
    [int]$TargetMinutes = 10
)

$ErrorActionPreference = 'Stop'

if ($Action -eq 'Mark') {
    if (-not $Event) { throw '-Event is required' }
    $dir = Split-Path $TimelinePath -Parent
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
    if (-not (Test-Path $TimelinePath)) { 'Event,Time' | Set-Content -Path $TimelinePath -Encoding UTF8 }
    Add-Content -Path $TimelinePath -Value ('{0},{1:yyyy-MM-dd HH:mm:ss}' -f $Event, (Get-Date))
    Write-Output "Marked $Event"
    return
}

$messages = foreach ($file in Get-ChildItem -Path $DropFolder -Filter *.eml) {
    $headers = Get-Content -Path $file.FullName -TotalCount 60
    $subject = ($headers | Where-Object { $_ -like 'Subject:*' } | Select-Object -First 1) -replace '^Subject:\s*', ''
    $dateLine = ($headers | Where-Object { $_ -like 'Date:*' } | Select-Object -First 1) -replace '^Date:\s*', ''
    $date = $file.LastWriteTime
    [datetime]$parsed = [datetime]::MinValue
    if ($dateLine -and [datetime]::TryParse(($dateLine -replace '\s*\(.*\)$', ''), [ref]$parsed)) { $date = $parsed }
    [pscustomobject]@{ Received = $date; Subject = $subject; File = $file.Name }
}

foreach ($row in Import-Csv -Path $TimelinePath) {
    $t0 = [datetime]$row.Time
    $pattern = $SubjectMatch[$row.Event]
    $hit = $messages | Where-Object { $_.Received -ge $t0 -and (-not $pattern -or $_.Subject -like "*$pattern*") } |
        Sort-Object Received | Select-Object -First 1
    $latency = if ($hit) { [math]::Round(($hit.Received - $t0).TotalMinutes, 1) } else { $null }
    [pscustomobject]@{
        Event          = $row.Event
        Triggered      = $t0
        FirstAlert     = if ($hit) { $hit.Received } else { 'none' }
        Subject        = if ($hit) { $hit.Subject } else { $null }
        LatencyMinutes = $latency
        WithinTarget   = ($null -ne $latency) -and ($latency -le $TargetMinutes)
    }
}
