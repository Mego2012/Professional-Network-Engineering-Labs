#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Takes a one-off bare-metal recovery backup to a network share before a patch window.

.DESCRIPTION
    Uses the WindowsServerBackup module (installs the feature if missing):
      - builds a one-time policy with bare-metal recovery (all critical volumes + system state)
      - target: a network share; the share credential is requested with Get-Credential (never stored)
      - starts the backup, waits, and prints the result and the version identifier
    A network-share target keeps only the latest version - fine for a pre-patch safety net, not
    as a retention strategy.

.PARAMETER NetworkPath
    UNC path of the backup share, for example \\dc01.corp.example.com\PrePatch.

.PARAMETER Credential
    Account with write access to the share. Prompted for if omitted.

.EXAMPLE
    .\Invoke-LabPrePatchBackup.ps1 -NetworkPath \\dc01.corp.example.com\PrePatch -WhatIf

.NOTES
    Lab: win-lab-04-06-02-wsus-rings-and-reporting. Static review only - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][ValidatePattern('^\\\\[^\\]+\\[^\\]+')][string]$NetworkPath,
    [System.Management.Automation.PSCredential]
    [System.Management.Automation.Credential()]
    $Credential = [System.Management.Automation.PSCredential]::Empty
)

$ErrorActionPreference = 'Stop'

if (-not (Get-WindowsFeature -Name Windows-Server-Backup).Installed -and
    $PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Install Windows Server Backup')) {
    Install-WindowsFeature -Name Windows-Server-Backup | Out-Null
}
Import-Module WindowsServerBackup

if ($PSCmdlet.ShouldProcess($NetworkPath, "One-time bare-metal recovery backup of $env:COMPUTERNAME")) {
    if ($Credential -eq [System.Management.Automation.PSCredential]::Empty) {
        $Credential = Get-Credential -Message "Account with write access to $NetworkPath"
    }
    $policy = New-WBPolicy
    Add-WBBareMetalRecovery -Policy $policy
    Add-WBSystemState -Policy $policy
    $target = New-WBBackupTarget -NetworkPath $NetworkPath -Credential $Credential
    Add-WBBackupTarget -Policy $policy -Target $target
    Set-WBVssBackupOption -Policy $policy -VssFullBackup
    Start-WBBackup -Policy $policy
    $job = Get-WBJob -Previous 1
    $job | Format-List StartTime, EndTime, JobState, HResult, ErrorDescription
    Get-WBBackupSet -BackupTarget $target | Sort-Object BackupTime | Select-Object -Last 1 |
        Format-List BackupTime, VersionId, RecoverableItems
}
