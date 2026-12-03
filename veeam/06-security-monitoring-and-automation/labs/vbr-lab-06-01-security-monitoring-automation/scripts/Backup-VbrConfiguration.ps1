<#
.SYNOPSIS
    Checks the Veeam configuration backup job and runs it on demand.

.DESCRIPTION
    Implements Task 5 of lab vbr-lab-06-01-security-monitoring-automation. Run on VBR01.
      1. Connects to the backup server (console credentials prompted).
      2. Shows the configuration backup job properties (property names vary between versions,
         so the whole object is printed for the learner to inspect).
      3. Warns when the target repository is located on the backup server itself.
      4. Starts the configuration backup job (-Run) and lists the newest .bco files found under
         the optional -ExpectedPath (for example \\REPO02\D$\VeeamConfigBackup) to prove that
         the backup arrived.
    Target repository and encryption are configured in the console
    (main menu > Configuration Backup) as described in the lab README.

.PARAMETER Run
    Start the configuration backup job now.

.PARAMETER ExpectedPath
    UNC or local path where .bco files are expected (optional, for verification).

.EXAMPLE
    .\Backup-VbrConfiguration.ps1 -Run -WhatIf

.EXAMPLE
    .\Backup-VbrConfiguration.ps1 -Run -ExpectedPath '\\10.0.100.46\D$\VeeamConfigBackup'

.NOTES
    Lab: vbr-lab-06-01-security-monitoring-automation. Validation status: static review.
    Veeam PowerShell reference: https://helpcenter.veeam.com/docs/vbr/powershell/
    Cmdlets used: Connect-VBRServer, Get-VBRConfigurationBackupJob, Start-VBRConfigurationBackupJob,
    Get-VBRBackupRepository, Get-VBRServer, Disconnect-VBRServer.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [switch]$Run,

    [string]$ExpectedPath
)

$ErrorActionPreference = 'Stop'
Import-Module Veeam.Backup.PowerShell
Connect-VBRServer -Server localhost -Credential (Get-Credential -Message 'Veeam console account')
try {
    $job = Get-VBRConfigurationBackupJob
    $job | Format-List * | Out-String | Write-Verbose

    # Warn if any repository that lives on the backup server is the likely target.
    $local = Get-VBRServer -Type Local
    $localRepos = Get-VBRBackupRepository | Where-Object { $_.HostId -eq $local.Id }
    $jobText = ($job | Format-List * | Out-String)
    foreach ($r in $localRepos) {
        if ($jobText -match [regex]::Escape($r.Name)) {
            Write-Warning "Configuration backup appears to target '$($r.Name)' on the backup server itself. Use REPO02 or an immutable repository."
        }
    }

    if ($Run -and $PSCmdlet.ShouldProcess('Configuration backup job', 'Start')) {
        Start-VBRConfigurationBackupJob | Out-Null
    }

    if ($ExpectedPath) {
        Get-ChildItem -Path $ExpectedPath -Filter '*.bco' -Recurse -ErrorAction SilentlyContinue |
            Sort-Object LastWriteTime -Descending |
            Select-Object -First 3 Name, LastWriteTime, @{ n = 'SizeMB'; e = { [math]::Round($_.Length / 1MB, 1) } }
    }
}
finally {
    Disconnect-VBRServer
}
