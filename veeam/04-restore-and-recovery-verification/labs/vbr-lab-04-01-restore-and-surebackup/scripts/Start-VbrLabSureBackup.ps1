<#
.SYNOPSIS
    Starts the SureBackup job of the lab and reports the result of the latest SureBackup sessions.

.DESCRIPTION
    Implements Task 7 of lab vbr-lab-04-01-restore-and-surebackup. Run on VBR01.
      1. Checks the static route to the masquerade network (created by VBR while the virtual lab
         runs; shown here so learners see it).
      2. Starts the SureBackup job (default SB-APP01) unless -ReportOnly is given.
      3. Lists the latest SureBackup sessions with result.
    Uses the SureBackup cmdlets introduced in VBR v12 (Get-VBRSureBackupJob, Start-VBRSureBackupJob,
    Get-VBRSureBackupSession). On v11 and earlier the equivalents were Get-VSBJob / Start-VSBJob.

.PARAMETER JobName
    SureBackup job name (default SB-APP01).

.PARAMETER MasqueradeNetwork
    Masquerade network prefix to look for in the routing table (default 10.199.100.0).

.PARAMETER ReportOnly
    Do not start the job, only report.

.EXAMPLE
    .\Start-VbrLabSureBackup.ps1 -WhatIf

.EXAMPLE
    .\Start-VbrLabSureBackup.ps1 -ReportOnly

.NOTES
    Lab: vbr-lab-04-01-restore-and-surebackup. Validation status: static review.
    Veeam PowerShell reference: https://helpcenter.veeam.com/docs/vbr/powershell/
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$JobName = 'SB-APP01',

    [string]$MasqueradeNetwork = '10.199.100.0',

    [switch]$ReportOnly
)

$ErrorActionPreference = 'Stop'
Import-Module Veeam.Backup.PowerShell
Connect-VBRServer -Server localhost -Credential (Get-Credential -Message 'Veeam console account')
try {
    $job = Get-VBRSureBackupJob -Name $JobName
    if (-not $job) { throw "SureBackup job '$JobName' not found. Create it in the console (Task 6)." }

    if (-not $ReportOnly -and $PSCmdlet.ShouldProcess($JobName, 'Start SureBackup job')) {
        Start-VBRSureBackupJob -Job $job | Out-Null
    }

    $route = Get-NetRoute -DestinationPrefix "$MasqueradeNetwork/24" -ErrorAction SilentlyContinue
    if ($route) {
        Write-Verbose "Masquerade route present: $MasqueradeNetwork/24 via $($route.NextHop)"
    }
    else {
        Write-Verbose "No route to $MasqueradeNetwork/24 right now (normal when the virtual lab is not running)."
    }

    Get-VBRSureBackupSession |
        Where-Object { $_.JobName -eq $JobName } |
        Sort-Object CreationTime -Descending |
        Select-Object -First 5 JobName, Result, CreationTime, EndTime
}
finally {
    Disconnect-VBRServer
}
