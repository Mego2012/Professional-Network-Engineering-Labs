<#
.SYNOPSIS
    Reports the latest result of every VM, backup copy and agent job in Veeam Backup & Replication.

.DESCRIPTION
    Used in lab vbr-lab-03-01-hyperv-and-agent-backup (Task 7) and in later modules. Read-only.
    For each backup session in the last -Hours hours, returns the job name, result, start/end time
    and duration; also lists agent backup jobs and protection groups so you can confirm the agent
    side is configured. Export the output with Export-Csv for a daily report.

.PARAMETER Hours
    Look-back window in hours (default 24).

.EXAMPLE
    .\Get-VbrJobReport.ps1 -Hours 48 | Format-Table -AutoSize

.EXAMPLE
    .\Get-VbrJobReport.ps1 | Export-Csv -Path .\vbr-report.csv -NoTypeInformation

.NOTES
    Lab: vbr-lab-03-01-hyperv-and-agent-backup. Validation status: static review.
    Veeam PowerShell reference: https://helpcenter.veeam.com/docs/vbr/powershell/
    Cmdlets used: Connect-VBRServer, Get-VBRBackupSession, Get-VBRComputerBackupJob,
    Get-VBRProtectionGroup, Disconnect-VBRServer.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateRange(1, 720)]
    [int]$Hours = 24
)

$ErrorActionPreference = 'Stop'
Import-Module Veeam.Backup.PowerShell
Connect-VBRServer -Server localhost -Credential (Get-Credential -Message 'Veeam console account')
try {
    $since = (Get-Date).AddHours(-$Hours)
    Get-VBRBackupSession |
        Where-Object { $_.CreationTime -ge $since } |
        Sort-Object CreationTime -Descending |
        Select-Object JobName, Result,
            @{ n = 'Start'; e = { $_.CreationTime } },
            @{ n = 'End'; e = { $_.EndTime } },
            @{ n = 'Minutes'; e = { if ($_.EndTime -gt $_.CreationTime) { [math]::Round(($_.EndTime - $_.CreationTime).TotalMinutes, 1) } } }

    Write-Verbose 'Agent backup jobs:'
    Get-VBRComputerBackupJob | ForEach-Object { Write-Verbose ("  {0} ({1})" -f $_.Name, $_.Mode) }
    Write-Verbose 'Protection groups:'
    Get-VBRProtectionGroup | ForEach-Object { Write-Verbose ("  {0}" -f $_.Name) }
}
finally {
    Disconnect-VBRServer
}
