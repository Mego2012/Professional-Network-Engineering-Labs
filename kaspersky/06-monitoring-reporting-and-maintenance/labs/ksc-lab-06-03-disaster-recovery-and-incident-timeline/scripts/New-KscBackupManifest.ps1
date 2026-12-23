<#
.SYNOPSIS
    Writes a JSON manifest next to a Kaspersky Security Center backup that records what a
    restore needs to match: host name, FQDN, IP address, KSC build, SQL Server version/instance,
    service account and the Administration Server certificate thumbprint.

.DESCRIPTION
    Read-only on the server; writes kscbackup-manifest.json into -BackupPath. klbackup restores
    only onto the same KSC version and the agents trust the backed-up certificate, so the
    rebuild must reproduce these values. Contains no secrets (no passwords, no private keys).
    Supports -WhatIf.

.EXAMPLE
    .\New-KscBackupManifest.ps1 -BackupPath D:\KSCBackup\20261223-0200

.NOTES
    Lab: ksc-lab-06-03-disaster-recovery-and-incident-timeline. Validation status: static review.
    Certificate path: default KSC for Windows data folder; verify for your version.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [string]$BackupPath,
    [string]$SqlInstance = '.\KSCSQL',
    [string]$CertificatePath = (Join-Path -Path $env:ProgramData -ChildPath 'KasperskyLab\adminkit\1093\cert\klserver.cer')
)

$ErrorActionPreference = 'Stop'

$keys = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
$ksc = Get-ItemProperty -Path $keys -ErrorAction SilentlyContinue |
    Where-Object { $_.PSObject.Properties['DisplayName'] -and $_.DisplayName -like 'Kaspersky Security Center*Administration Server*' } |
    Select-Object -First 1

$sqlVersion = $null
if (Get-Command -Name sqlcmd -ErrorAction SilentlyContinue) {
    $sqlVersion = (& sqlcmd -S $SqlInstance -E -h -1 -W -Q "SET NOCOUNT ON; SELECT CAST(SERVERPROPERTY('ProductVersion') AS nvarchar(64)) + ' ' + CAST(SERVERPROPERTY('Edition') AS nvarchar(128))" 2>&1 | Select-Object -First 1)
}

$thumb = $null
if (Test-Path -LiteralPath $CertificatePath) {
    $thumb = [System.Security.Cryptography.X509Certificates.X509Certificate2]::new($CertificatePath).Thumbprint
}

$ip = (Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.PrefixOrigin -ne 'WellKnown' -and $_.IPAddress -notlike '169.254.*' } | Select-Object -First 1).IPAddress
$svc = Get-CimInstance -ClassName Win32_Service -Filter "Name='kladminserver'" -ErrorAction SilentlyContinue

$manifest = [ordered]@{
    CreatedUtc            = (Get-Date).ToUniversalTime().ToString('s')
    ComputerName          = $env:COMPUTERNAME
    Fqdn                  = [System.Net.Dns]::GetHostEntry($env:COMPUTERNAME).HostName
    IPv4                  = $ip
    KscProduct            = if ($ksc) { $ksc.DisplayName } else { $null }
    KscVersion            = if ($ksc) { $ksc.DisplayVersion } else { $null }
    SqlInstance           = $SqlInstance
    SqlVersion            = $sqlVersion
    ServiceAccount        = if ($svc) { $svc.StartName } else { $null }
    CertificateThumbprint = $thumb
}

$file = Join-Path -Path $BackupPath -ChildPath 'kscbackup-manifest.json'
if ($PSCmdlet.ShouldProcess($file, 'Write backup manifest')) {
    $manifest | ConvertTo-Json | Set-Content -LiteralPath $file -Encoding UTF8
    Write-Output "Manifest written: $file"
}
[pscustomobject]$manifest
