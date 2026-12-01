<#
.SYNOPSIS
    Runs (and optionally schedules) a system state backup with Windows Server Backup.

.DESCRIPTION
    Installs the Windows-Server-Backup feature if needed, runs a one-off system state backup to
    the target volume with wbadmin and, with -Schedule, creates a daily WSB policy containing
    system state and bare-metal recovery to the given disk number. Ends with the WSB summary.

.PARAMETER BackupTarget
    Target volume for the one-off backup, for example E:.

.PARAMETER Schedule
    Also configure the daily scheduled policy.

.PARAMETER DiskNumber
    Disk number dedicated to scheduled backups (it will be formatted by WSB).

.PARAMETER ScheduleTime
    Daily backup time (HH:mm).

.EXAMPLE
    .\Start-LabSystemStateBackup.ps1 -BackupTarget E: -WhatIf

.EXAMPLE
    .\Start-LabSystemStateBackup.ps1 -BackupTarget E: -Schedule -DiskNumber 2 -ScheduleTime 02:00

.NOTES
    Lab: win-lab-05-05-ad-backup-and-restore. Run elevated on DC02. A disk used by a WSB schedule
    is dedicated to backups and is reformatted.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^[D-Zd-z]:$')]
    [string]$BackupTarget,

    [Parameter()]
    [switch]$Schedule,

    [Parameter()]
    [ValidateRange(1, 64)]
    [int]$DiskNumber = 2,

    [Parameter()]
    [ValidatePattern('^([01]\d|2[0-3]):[0-5]\d$')]
    [string]$ScheduleTime = '02:00'
)

try {
    if (-not (Get-WindowsFeature -Name Windows-Server-Backup).Installed) {
        if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Install Windows-Server-Backup feature')) {
            Install-WindowsFeature -Name Windows-Server-Backup -IncludeManagementTools -ErrorAction Stop | Out-Null
        }
    }

    if ($PSCmdlet.ShouldProcess($BackupTarget, 'Run system state backup (wbadmin)')) {
        $started = Get-Date
        & wbadmin.exe start systemstatebackup "-backupTarget:$BackupTarget" -quiet
        if ($LASTEXITCODE -ne 0) { throw "wbadmin returned exit code $LASTEXITCODE" }
        Write-Verbose -Message ("System state backup took {0:N1} minutes" -f ((Get-Date) - $started).TotalMinutes)
    }

    if ($Schedule -and $PSCmdlet.ShouldProcess("Disk $DiskNumber", "Create daily WSB policy at $ScheduleTime (disk will be formatted)")) {
        $policy = New-WBPolicy
        Add-WBSystemState -Policy $policy
        Add-WBBareMetalRecovery -Policy $policy
        $disk = Get-WBDisk | Where-Object -FilterScript { $_.DiskNumber -eq $DiskNumber }
        if (-not $disk) { throw "Disk $DiskNumber not found by Get-WBDisk" }
        $target = New-WBBackupTarget -Disk $disk -Label 'ACADEMY-WSB'
        Add-WBBackupTarget -Policy $policy -Target $target -Force | Out-Null
        Set-WBSchedule -Policy $policy -Schedule ([datetime]::ParseExact($ScheduleTime, 'HH:mm', $null)) | Out-Null
        Set-WBPolicy -Policy $policy -Force -ErrorAction Stop
    }

    Get-WBSummary | Select-Object -Property LastSuccessfulBackupTime, LastBackupResultHR, NextBackupTime, NumberOfVersions
}
catch {
    Write-Error -Message "Backup failed: $($_.Exception.Message)"
    exit 1
}
