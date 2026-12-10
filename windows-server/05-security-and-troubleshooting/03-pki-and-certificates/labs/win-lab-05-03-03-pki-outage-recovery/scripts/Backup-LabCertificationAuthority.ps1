<#
.SYNOPSIS
    Backs up a certification authority: database, private key, registry configuration and templates.

.DESCRIPTION
    Creates a dated folder under -BackupRoot and writes:
      - the CA database and logs, and the CA certificate with its private key (Backup-CARoleService),
        protected by a password typed at a secure prompt (never stored);
      - the CA registry configuration (reg export ...\CertSvc\Configuration);
      - the list of published templates (certutil -catemplates) and the CAPolicy.inf if present.
    Take a backup before every recovery action and store it offline. Supports -WhatIf.

.PARAMETER BackupRoot
    Root folder for backups. Default: E:\CABackup.

.PARAMETER DatabaseOnly
    Back up only the database (no private key) - for routine daily backups.

.EXAMPLE
    .\Backup-LabCertificationAuthority.ps1 -WhatIf

.EXAMPLE
    .\Backup-LabCertificationAuthority.ps1 -BackupRoot E:\CABackup

.NOTES
    Lab: win-lab-05-03-03-pki-outage-recovery. Run elevated on CA-ISS01 (or CA-ROOT01) as a member of
    local Administrators / Backup Operators on the CA. Requires the ADCSAdministration module.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
param(
    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$BackupRoot = 'E:\CABackup',

    [Parameter()]
    [switch]$DatabaseOnly
)

Import-Module -Name ADCSAdministration -ErrorAction Stop
$target = Join-Path -Path $BackupRoot -ChildPath ('{0}-{1:yyyyMMdd-HHmm}' -f $env:COMPUTERNAME, (Get-Date))

try {
    if (-not $PSCmdlet.ShouldProcess($target, 'Back up CA database, key, registry and templates')) { return }
    New-Item -Path $target -ItemType Directory -Force | Out-Null

    if ($DatabaseOnly) {
        Backup-CARoleService -Path $target -DatabaseOnly -ErrorAction Stop
    }
    else {
        $keyPassword = Read-Host -AsSecureString -Prompt 'Password to protect the CA private key backup (PKCS#12)'
        Backup-CARoleService -Path $target -Password $keyPassword -ErrorAction Stop
    }

    & reg.exe export 'HKLM\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration' (Join-Path -Path $target -ChildPath 'CertSvc-Configuration.reg') /y | Out-Null
    & certutil.exe -catemplates | Set-Content -Path (Join-Path -Path $target -ChildPath 'catemplates.txt')
    if (Test-Path -Path "$env:SystemRoot\CAPolicy.inf") { Copy-Item -Path "$env:SystemRoot\CAPolicy.inf" -Destination $target }

    Get-ChildItem -Path $target -Recurse | Select-Object -Property FullName, Length, LastWriteTime
}
catch {
    Write-Error -Message "CA backup failed: $($_.Exception.Message)"
    exit 1
}
