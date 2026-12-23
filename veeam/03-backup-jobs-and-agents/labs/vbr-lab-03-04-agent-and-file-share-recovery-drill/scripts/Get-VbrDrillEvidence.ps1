<#
.SYNOPSIS
    Collects read-only evidence for the agent and file share recovery drill (lab 03-04).

.DESCRIPTION
    Runs on VBR01. Connects with Get-Credential, then writes to -OutFolder:
      - the last sessions of the agent job (Get-VBRComputerBackupJobSession) and of the file backup job
        (Get-VBRUnstructuredBackupSession) with result and times,
      - the restore sessions started during the drill window (Get-VBRRestoreSession, filtered by -Since),
      - a drill timeline built from the times you pass (-IncidentTime, -DetectedTime, -RecoveredTime) with
        RPO (incident - last good backup end) and RTO (recovered - incident) against the targets.
    Nothing is changed in VBR. Property names of session objects can differ between builds; missing
    properties are shown as empty rather than failing.

.EXAMPLE
    .\Get-VbrDrillEvidence.ps1 -Since (Get-Date).AddHours(-6) -IncidentTime '2026-12-22 10:15' `
        -DetectedTime '2026-12-22 10:24' -RecoveredTime '2026-12-22 10:52'

.NOTES
    Lab: vbr-lab-03-04-agent-and-file-share-recovery-drill. Validation status: static review (not executed).
#>
[CmdletBinding()]
param(
    [string]$Server = 'localhost',
    [string]$AgentJob = 'AJ-FS02-OS',
    [string]$FileJob = 'FB-PROJECTS',
    [datetime]$Since = (Get-Date).AddHours(-12),
    [datetime]$IncidentTime,
    [datetime]$DetectedTime,
    [datetime]$RecoveredTime,
    [ValidateRange(1, 1440)]
    [int]$RtoTargetMinutes = 60,
    [ValidateRange(1, 1440)]
    [int]$RpoTargetMinutes = 1440,
    [string]$OutFolder = 'C:\Drill\03-04'
)

$ErrorActionPreference = 'Stop'
Import-Module Veeam.Backup.PowerShell -ErrorAction Stop
Connect-VBRServer -Server $Server -Credential (Get-Credential -Message "Veeam Backup & Replication on $Server")

function Select-SessionInfo {
    param([Parameter(ValueFromPipeline)]$Session)
    process {
        [pscustomobject]@{
            Name         = $Session.Name
            Result       = $Session.Result
            CreationTime = $Session.CreationTime
            EndTime      = $Session.EndTime
        }
    }
}

try {
    if (-not (Test-Path $OutFolder)) { New-Item -ItemType Directory -Path $OutFolder | Out-Null }

    $agent = @(Get-VBRComputerBackupJobSession -Name $AgentJob | Sort-Object CreationTime -Descending |
        Select-Object -First 5 | Select-SessionInfo)
    $file = @(Get-VBRUnstructuredBackupSession -Name "$FileJob*" | Sort-Object CreationTime -Descending |
        Select-Object -First 5 | Select-SessionInfo)
    $restores = @(Get-VBRRestoreSession | Where-Object { $_.CreationTime -ge $Since } | Select-SessionInfo)

    $agent | Export-Csv (Join-Path $OutFolder 'agent-sessions.csv') -NoTypeInformation
    $file | Export-Csv (Join-Path $OutFolder 'file-sessions.csv') -NoTypeInformation
    $restores | Export-Csv (Join-Path $OutFolder 'restore-sessions.csv') -NoTypeInformation

    if ($PSBoundParameters.ContainsKey('IncidentTime') -and $PSBoundParameters.ContainsKey('RecoveredTime')) {
        $lastGood = $file | Where-Object { $_.Result -eq 'Success' -and $_.EndTime -and $_.EndTime -le $IncidentTime } |
            Sort-Object EndTime -Descending | Select-Object -First 1
        $rpo = if ($lastGood) { [math]::Round(($IncidentTime - $lastGood.EndTime).TotalMinutes, 0) } else { $null }
        $rto = [math]::Round(($RecoveredTime - $IncidentTime).TotalMinutes, 0)
        $timeline = [pscustomobject]@{
            IncidentTime     = $IncidentTime
            DetectedTime     = $DetectedTime
            RecoveredTime    = $RecoveredTime
            LastGoodBackup   = if ($lastGood) { $lastGood.EndTime } else { 'none before incident' }
            RpoMinutes       = $rpo
            RpoMet           = ($null -ne $rpo) -and ($rpo -le $RpoTargetMinutes)
            RtoMinutes       = $rto
            RtoMet           = $rto -le $RtoTargetMinutes
            DetectionMinutes = if ($PSBoundParameters.ContainsKey('DetectedTime')) { [math]::Round(($DetectedTime - $IncidentTime).TotalMinutes, 0) } else { $null }
        }
        $timeline | Export-Clixml (Join-Path $OutFolder 'timeline.xml')
        $timeline
    }
    Write-Output "Evidence written to $OutFolder (agent $($agent.Count), file $($file.Count), restore $($restores.Count) sessions)"
}
finally {
    Disconnect-VBRServer
}
