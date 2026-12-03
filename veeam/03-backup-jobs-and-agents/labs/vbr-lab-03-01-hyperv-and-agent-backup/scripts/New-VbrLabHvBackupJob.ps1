<#
.SYNOPSIS
    Creates the lab Hyper-V backup job BJ-HV-AAP, its schedule and an encryption key.

.DESCRIPTION
    Implements Task 3 of lab vbr-lab-03-01-hyperv-and-agent-backup. Run on VBR01.
      1. Connects to the backup server (console credentials prompted).
      2. Finds the Hyper-V VMs (default APP01, FS01) with Find-VBRHvEntity.
      3. Creates job BJ-HV-AAP targeting LAB-REPO-01 with Add-VBRHvBackupJob.
      4. Sets a daily 22:00 schedule and enables it.
      5. Optionally (-CreateEncryptionKey) creates an encryption key from a password typed
         at a secure prompt. The key is then selected in the job's storage settings in the
         console (Task 4) - the password never appears in this file or in the transcript.
    Application-aware processing, guest credentials and log handling are configured in the
    console (Task 4) because their PowerShell objects differ between VBR versions.

.PARAMETER JobName
    Name of the job (default BJ-HV-AAP).

.PARAMETER VMName
    Hyper-V VM names to protect.

.PARAMETER RepositoryName
    Target repository (default LAB-REPO-01).

.PARAMETER StartTime
    Daily start time HH:mm (default 22:00).

.PARAMETER CreateEncryptionKey
    Prompt for an encryption password and store it as a VBR encryption key.

.PARAMETER RunNow
    Start the job asynchronously after creating it.

.EXAMPLE
    .\New-VbrLabHvBackupJob.ps1 -WhatIf

.EXAMPLE
    .\New-VbrLabHvBackupJob.ps1 -CreateEncryptionKey -RunNow -Verbose

.NOTES
    Lab: vbr-lab-03-01-hyperv-and-agent-backup. Validation status: static review.
    Veeam PowerShell reference: https://helpcenter.veeam.com/docs/vbr/powershell/
    Cmdlets used: Connect-VBRServer, Find-VBRHvEntity, Get-VBRBackupRepository, Get-VBRJob,
    Add-VBRHvBackupJob, Set-VBRJobSchedule, Enable-VBRJobSchedule, Add-VBREncryptionKey,
    Start-VBRJob, Disconnect-VBRServer.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidatePattern('^[A-Za-z0-9 _-]+$')]
    [string]$JobName = 'BJ-HV-AAP',

    [string[]]$VMName = @('APP01', 'FS01'),

    [string]$RepositoryName = 'LAB-REPO-01',

    [ValidatePattern('^([01]\d|2[0-3]):[0-5]\d$')]
    [string]$StartTime = '22:00',

    [switch]$CreateEncryptionKey,

    [switch]$RunNow
)

$ErrorActionPreference = 'Stop'
Import-Module Veeam.Backup.PowerShell
Connect-VBRServer -Server localhost -Credential (Get-Credential -Message 'Veeam console account')
try {
    $repo = Get-VBRBackupRepository -Name $RepositoryName
    if (-not $repo) { throw "Repository $RepositoryName not found." }

    $entities = Find-VBRHvEntity -Name $VMName
    $missing = $VMName | Where-Object { $_ -notin $entities.Name }
    if ($missing) { throw "VM(s) not found on managed Hyper-V hosts: $($missing -join ', ')" }

    $job = Get-VBRJob -Name $JobName
    if ($job) {
        Write-Verbose "Job $JobName already exists - not recreated."
    }
    elseif ($PSCmdlet.ShouldProcess($JobName, "Create Hyper-V backup job for $($VMName -join ', ') to $RepositoryName")) {
        $job = Add-VBRHvBackupJob -Name $JobName -Entity $entities -BackupRepository $repo `
            -Description 'Lab 03-01: application-aware, encrypted, daily'
    }

    if ($job -and $PSCmdlet.ShouldProcess($JobName, "Schedule daily at $StartTime")) {
        Set-VBRJobSchedule -Job $job -Daily -At $StartTime | Out-Null
        Enable-VBRJobSchedule -Job $job | Out-Null
    }

    if ($CreateEncryptionKey -and $PSCmdlet.ShouldProcess('Encryption keys', "Add key for $JobName")) {
        $pw1 = Read-Host -AsSecureString -Prompt 'Encryption password'
        $pw2 = Read-Host -AsSecureString -Prompt 'Repeat encryption password'
        $plain1 = [System.Net.NetworkCredential]::new('', $pw1).Password
        $plain2 = [System.Net.NetworkCredential]::new('', $pw2).Password
        $same = $plain1 -ceq $plain2
        $plain1 = $null; $plain2 = $null
        if (-not $same) { throw 'Passwords do not match - no key created.' }
        $hint = Read-Host -Prompt 'Password hint (where the password is stored, NOT the password)'
        Add-VBREncryptionKey -Password $pw1 -Description "$JobName - hint: $hint" | Out-Null
        Write-Warning 'Store the password in the team password vault NOW. Lost password = unrecoverable backups unless Enterprise Manager key protection or KMS is in place.'
    }

    if ($RunNow -and $job -and $PSCmdlet.ShouldProcess($JobName, 'Start job')) {
        Start-VBRJob -Job $job -RunAsync | Out-Null
    }

    Get-VBRJob -Name $JobName | Select-Object Name, JobType, IsScheduleEnabled | Format-List
}
finally {
    Disconnect-VBRServer
}
