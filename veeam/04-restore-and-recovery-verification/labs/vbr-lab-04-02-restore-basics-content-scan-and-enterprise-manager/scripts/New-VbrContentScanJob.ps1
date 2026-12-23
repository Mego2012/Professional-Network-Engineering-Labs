<#
.SYNOPSIS
    Creates (or reports on) a SureBackup job in "backup verification and content scan only" mode for one backup
    job and one file backup job, then lists the last sessions and task results.

.DESCRIPTION
    Runs on VBR01. A content scan SureBackup job needs no virtual lab and no application group: it runs a CRC
    integrity check of the backup files and, optionally, an antivirus/YARA scan of their content.
      -Action Create   creates job -Name with disk content validation and malware scan for -BackupJob and
                       (optional) -FileBackupJob. The job is created without a schedule; start it from the console
                       or with Start-VBRSureBackupJob.
      -Action Report   read-only: last 5 sessions of -Name with result and duration, plus task results of the last one.
    Credentials are requested with Get-Credential; nothing is stored.

.EXAMPLE
    .\New-VbrContentScanJob.ps1 -Action Create -Name 'SB-SCAN-LAB' -BackupJob 'BJ-HV-AAP' -FileBackupJob 'FB-PROJECTS'
    .\New-VbrContentScanJob.ps1 -Action Report -Name 'SB-SCAN-LAB'

.NOTES
    Lab: vbr-lab-04-02-restore-basics-content-scan-and-enterprise-manager. Validation status: static review (not executed).
    Cmdlets per the v13 PowerShell reference: Add-VBRSureBackupContentScanJob, New-VBRSureBackupLinkedJob,
    New-VBRSureBackupJobVerificationOptions, Get-VBRSureBackupSession (Enterprise edition or higher),
    Get-VBRSureBackupTaskSession.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateSet('Create', 'Report')]
    [string]$Action,
    [string]$Server = 'localhost',
    [string]$Name = 'SB-SCAN-LAB',
    [string]$BackupJob = 'BJ-HV-AAP',
    [string]$FileBackupJob
)

$ErrorActionPreference = 'Stop'
Import-Module Veeam.Backup.PowerShell -ErrorAction Stop
Connect-VBRServer -Server $Server -Credential (Get-Credential -Message "Veeam Backup & Replication on $Server")

try {
    switch ($Action) {
        'Create' {
            $job = Get-VBRJob -Name $BackupJob
            if (-not $job) { throw "Backup job '$BackupJob' not found" }
            $params = @{
                Name                = $Name
                Description         = 'Lab 04-02: CRC integrity and malware scan without virtual lab'
                LinkedJob           = (New-VBRSureBackupLinkedJob -Job $job)
                VerificationOptions = (New-VBRSureBackupJobVerificationOptions -EnableDiskContentValidation -EnableMalwareScan)
            }
            if ($FileBackupJob) {
                $fjob = Get-VBRUnstructuredBackupJob | Where-Object Name -eq $FileBackupJob
                if (-not $fjob) { throw "File backup job '$FileBackupJob' not found" }
                $params.UnstructuredLinkedJob = $fjob
            }
            if ($PSCmdlet.ShouldProcess($Name, 'Create content scan SureBackup job')) {
                $sb = Add-VBRSureBackupContentScanJob @params
                Write-Output "Created SureBackup job $($sb.Name). Start it in the console or with Start-VBRSureBackupJob."
            }
        }
        'Report' {
            $sessions = @(Get-VBRSureBackupSession -Name $Name | Sort-Object CreationTime -Descending | Select-Object -First 5)
            if ($sessions.Count -eq 0) { Write-Warning "No sessions for '$Name' yet"; return }
            $sessions | Select-Object Name, Result, State, CreationTime, EndTime,
                @{ n = 'Minutes'; e = { if ($_.EndTime -and $_.EndTime -gt $_.CreationTime) { [math]::Round(($_.EndTime - $_.CreationTime).TotalMinutes, 1) } } } |
                Format-Table -AutoSize | Out-String | Write-Output
            Get-VBRSureBackupTaskSession -Session $sessions[0] |
                Select-Object Name, Result, Status | Format-Table -AutoSize | Out-String | Write-Output
        }
    }
}
finally {
    Disconnect-VBRServer
}
