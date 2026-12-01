#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Configures a nightly Windows Server Backup of system state and bare-metal recovery.

.DESCRIPTION
    Installs the Windows Server Backup feature, refuses a critical volume as target,
    builds a policy with system state + BMR to the target volume at the given time,
    applies it (one scheduled policy per server), optionally runs it immediately and
    prints the backup summary and available versions.

.PARAMETER TargetVolume
    Non-critical target volume, for example E:.

.PARAMETER ScheduleTime
    Daily start time (HH:mm). Default 21:00.

.PARAMETER RunNow
    Run the policy once immediately after saving it.

.EXAMPLE
    .\Set-LabServerBackup.ps1 -TargetVolume E: -ScheduleTime 21:00 -RunNow -WhatIf

.NOTES
    Lab: win-lab-04-06-wsus-and-backup. Static review only.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][ValidatePattern('^[D-Zd-z]:$')][string]$TargetVolume,
    [ValidatePattern('^([01]\d|2[0-3]):[0-5]\d$')][string]$ScheduleTime = '21:00',
    [switch]$RunNow
)

$ErrorActionPreference = 'Stop'

if (-not (Get-WindowsFeature -Name Windows-Server-Backup).Installed) {
    if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Install Windows Server Backup')) {
        Install-WindowsFeature -Name Windows-Server-Backup | Out-Null
    }
}
Import-Module WindowsServerBackup

# Critical volumes = system volume + volume holding the Windows directory (simplified check)
$critical = @($env:SystemDrive)
if ($TargetVolume -in $critical) { throw "$TargetVolume is a critical volume; choose a separate data volume." }

$policy = New-WBPolicy
Add-WBSystemState -Policy $policy
Add-WBBareMetalRecovery -Policy $policy
$target = New-WBBackupTarget -VolumePath $TargetVolume
Add-WBBackupTarget -Policy $policy -Target $target | Out-Null
Set-WBSchedule -Policy $policy -Schedule ([datetime]::ParseExact($ScheduleTime, 'HH:mm', $null)) | Out-Null

if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, "Save scheduled backup policy (system state + BMR -> $TargetVolume at $ScheduleTime)")) {
    Set-WBPolicy -Policy $policy -Force
}

if ($RunNow -and $PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Run backup now')) {
    Start-WBBackup -Policy (Get-WBPolicy)
}

Get-WBSummary -ErrorAction SilentlyContinue | Format-List LastSuccessfulBackupTime, LastBackupResultHR, NumberOfVersions
Get-WBBackupSet -ErrorAction SilentlyContinue | Format-Table BackupTime, VersionId, RecoverableItems -AutoSize
