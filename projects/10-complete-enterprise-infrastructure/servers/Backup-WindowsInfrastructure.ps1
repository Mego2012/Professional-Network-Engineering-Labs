<#
.SYNOPSIS
    Configures scheduled system-state and bare-metal backups of a domain controller and
    exports GPOs (project 10-complete-enterprise-infrastructure).

.DESCRIPTION
    - Installs the Windows Server Backup feature.
    - Creates a Windows Server Backup policy with system state + bare-metal recovery,
      written to a dedicated volume (-TargetVolume, never the system volume) daily at -Time.
    - Optionally (-RunNow) starts an immediate one-off backup.
    - Exports all GPOs with Backup-GPO to -GpoBackupPath (GPOs are in SYSVOL and are
      included in system state, but a GPO backup allows restoring one GPO quickly).

    Run on DC01 and DC02, and on SRV-PKI01 (system state includes the CA database;
    additionally keep the CA private key backup from Install-EnterpriseCa.ps1 offline).
    Backups older than the tombstone lifetime (180 days) must never be restored to a DC.

    Static review only - not executed on an emulator.

.EXAMPLE
    .\Backup-ActiveDirectory.ps1 -TargetVolume E: -WhatIf

.EXAMPLE
    .\Backup-ActiveDirectory.ps1 -TargetVolume E: -RunNow -Verbose
#>
#Requires -Version 5.1
#Requires -RunAsAdministrator
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
param(
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[D-Zd-z]:$')]
    [string]$TargetVolume,

    [ValidatePattern('^\d{2}:\d{2}$')]
    [string]$Time = '21:00',

    [ValidateNotNullOrEmpty()]
    [string]$GpoBackupPath = 'E:\GPO-Backups',

    [switch]$RunNow
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if (-not (Get-WindowsFeature -Name Windows-Server-Backup).Installed -and
    $PSCmdlet.ShouldProcess('Windows-Server-Backup', 'Install feature')) {
    Install-WindowsFeature -Name Windows-Server-Backup -IncludeManagementTools | Out-Null
}
Import-Module WindowsServerBackup

$volume = Get-WBVolume -VolumePath $TargetVolume
$target = New-WBBackupTarget -Volume $volume

if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, "Daily system state + BMR backup to $TargetVolume at $Time")) {
    $policy = New-WBPolicy
    Add-WBSystemState -Policy $policy
    Add-WBBareMetalRecovery -Policy $policy
    Add-WBBackupTarget -Policy $policy -Target $target | Out-Null
    Set-WBVssBackupOption -Policy $policy -VssFullBackup
    Set-WBSchedule -Policy $policy -Schedule ([datetime]::ParseExact($Time, 'HH:mm', $null)) | Out-Null
    Set-WBPolicy -Policy $policy -Force
}

if ($RunNow -and $PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Start one-off backup now')) {
    $once = New-WBPolicy
    Add-WBSystemState -Policy $once
    Add-WBBackupTarget -Policy $once -Target $target | Out-Null
    Start-WBBackup -Policy $once
}

if ($PSCmdlet.ShouldProcess($GpoBackupPath, 'Back up all GPOs')) {
    $stamp = Join-Path -Path $GpoBackupPath -ChildPath (Get-Date -Format 'yyyyMMdd-HHmm')
    New-Item -Path $stamp -ItemType Directory -Force | Out-Null
    Backup-GPO -All -Path $stamp | Out-Null
    Write-Output "GPOs exported to $stamp"
}

Get-WBSummary | Select-Object LastSuccessfulBackupTime, NumberOfVersions, NextBackupTime | Format-List | Out-String | Write-Output
