#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Summarises NPS grant/deny events (6272/6273) and optionally backs up the NPS configuration.

.DESCRIPTION
    Reads Security log events 6272 (access granted) and 6273 (access denied)
    from the last N hours and extracts the user, client friendly name, network
    policy and reason code from the event XML. With -BackupPath the NPS
    configuration (policies, RADIUS clients - including shared secrets) is
    exported with Export-NpsConfiguration; protect that file.

.PARAMETER Hours
    How far back to search. Default 1.

.PARAMETER BackupPath
    Optional path for an XML export of the NPS configuration.

.EXAMPLE
    .\Get-NpsLabAuthEvent.ps1 -Hours 2 | Format-Table -AutoSize

.EXAMPLE
    .\Get-NpsLabAuthEvent.ps1 -BackupPath C:\NPS\nps-config.xml -WhatIf

.NOTES
    Lab: win-lab-03-03-nps-8021x-radius.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateRange(1, 720)]
    [int]$Hours = 1,

    [ValidatePattern('\.xml$')]
    [string]$BackupPath
)

$filter = @{ LogName = 'Security'; Id = 6272, 6273; StartTime = (Get-Date).AddHours(-$Hours) }
$events = Get-WinEvent -FilterHashtable $filter -ErrorAction SilentlyContinue

foreach ($evt in $events) {
    $data = @{}
    ([xml]$evt.ToXml()).Event.EventData.Data | ForEach-Object { $data[$_.Name] = $_.'#text' }
    [pscustomobject]@{
        TimeCreated = $evt.TimeCreated
        EventId     = $evt.Id
        Result      = $(if ($evt.Id -eq 6272) { 'Granted' } else { 'Denied' })
        User        = $data['SubjectUserName']
        Client      = $data['ClientName']
        Policy      = $data['NetworkPolicyName']
        Reason      = $data['ReasonCode']
    }
}

if ($BackupPath -and $PSCmdlet.ShouldProcess($BackupPath, 'Export NPS configuration (contains shared secrets)')) {
    $folder = Split-Path -Path $BackupPath -Parent
    if ($folder -and -not (Test-Path -Path $folder)) { New-Item -Path $folder -ItemType Directory | Out-Null }
    Export-NpsConfiguration -Path $BackupPath
    Write-Warning "Restrict NTFS permissions on $BackupPath - it contains RADIUS shared secrets."
}
