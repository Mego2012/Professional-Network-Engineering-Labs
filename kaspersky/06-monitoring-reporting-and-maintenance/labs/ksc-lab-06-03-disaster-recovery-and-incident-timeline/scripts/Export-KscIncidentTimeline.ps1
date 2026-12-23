<#
.SYNOPSIS
    Builds one incident timeline from two sources: events exported from a Kaspersky Security
    Center event selection (CSV) and the syslog copy received by the SIEM (the output file of
    Receive-SyslogTestMessage.ps1 from Lab 06-01).

.DESCRIPTION
    Read-only (writes only -OutFile). After a restore from backup, the KSC database lacks every
    event between the backup and the failure; the SIEM copy still has them. The script merges
    both sources, filters by device name and time window, sorts by time, marks each line with
    its source and, given -BackupTime and -RestoreTime, flags events that exist only in the SIEM
    because they fall into the gap.
    The CSV column names of a KSC export depend on the console language and version, so they are
    parameters. Syslog lines are expected as '<arrival time ISO 8601>  <sender>  <message>'.

.EXAMPLE
    .\Export-KscIncidentTimeline.ps1 -KscCsv C:\IR\ksc-events.csv -SyslogFile C:\IR\siem.log `
        -Device CL01 -From '2026-12-23 08:00' -To '2026-12-23 18:00' `
        -BackupTime '2026-12-23 10:00' -RestoreTime '2026-12-23 15:30' -OutFile C:\IR\timeline.csv

.NOTES
    Lab: ksc-lab-06-03-disaster-recovery-and-incident-timeline. Validation status: static review.
#>
[CmdletBinding()]
param(
    [string]$KscCsv,
    [string]$SyslogFile,
    [Parameter(Mandatory)]
    [string]$Device,
    [datetime]$From = (Get-Date).AddDays(-1),
    [datetime]$To = (Get-Date),
    [Nullable[datetime]]$BackupTime,
    [Nullable[datetime]]$RestoreTime,
    [string]$TimeColumn = 'Time',
    [string]$DeviceColumn = 'Device',
    [string]$EventColumn = 'Event',
    [string]$DescriptionColumn = 'Description',
    [string]$OutFile
)

$ErrorActionPreference = 'Stop'
if (-not $KscCsv -and -not $SyslogFile) { throw 'Give -KscCsv, -SyslogFile or both.' }

$rows = [System.Collections.Generic.List[object]]::new()

if ($KscCsv) {
    foreach ($r in (Import-Csv -LiteralPath $KscCsv)) {
        $t = [datetime]::MinValue
        if (-not [datetime]::TryParse($r.$TimeColumn, [ref]$t)) { continue }
        if ($r.$DeviceColumn -notlike "*$Device*") { continue }
        $rows.Add([pscustomobject]@{ Time = $t; Source = 'KSC'; Device = $r.$DeviceColumn; Event = $r.$EventColumn; Detail = $r.$DescriptionColumn })
    }
}

if ($SyslogFile) {
    foreach ($line in (Get-Content -LiteralPath $SyslogFile)) {
        $m = [regex]::Match($line, '^(\S+)\s+(\S+)\s+(.*)$')
        if (-not $m.Success) { continue }
        $t = [datetime]::MinValue
        if (-not [datetime]::TryParse($m.Groups[1].Value, [ref]$t)) { continue }
        $msg = $m.Groups[3].Value
        if ($msg -notmatch [regex]::Escape($Device)) { continue }
        $clean = $msg -replace '^<\d+>', ''
        $rows.Add([pscustomobject]@{ Time = $t; Source = 'SIEM'; Device = $Device; Event = $clean.Substring(0, [Math]::Min(80, $clean.Length)); Detail = $msg })
    }
}

$timeline = $rows | Where-Object { $_.Time -ge $From -and $_.Time -le $To } | Sort-Object -Property Time | ForEach-Object {
    $inGap = $BackupTime -and $RestoreTime -and $_.Time -gt $BackupTime -and $_.Time -lt $RestoreTime
    [pscustomobject]@{
        Time   = $_.Time.ToString('yyyy-MM-dd HH:mm:ss')
        Source = $_.Source
        Device = $_.Device
        Event  = $_.Event
        Gap    = if ($inGap) { 'between backup and restore' } else { '' }
        Detail = $_.Detail
    }
}

if ($OutFile) { $timeline | Export-Csv -LiteralPath $OutFile -NoTypeInformation -Encoding UTF8 }
$timeline
