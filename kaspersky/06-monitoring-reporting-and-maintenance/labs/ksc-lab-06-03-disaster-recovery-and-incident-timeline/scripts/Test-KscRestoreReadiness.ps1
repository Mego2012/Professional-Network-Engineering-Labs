<#
.SYNOPSIS
    Compares a rebuilt Administration Server with the manifest written at backup time and lists
    what must match before klbackup restore - and, after the restore, whether the certificate
    and services are back.

.DESCRIPTION
    Read-only. Reads kscbackup-manifest.json (New-KscBackupManifest.ps1) and compares host name,
    FQDN, IPv4, KSC version, SQL instance/version and service account with the current server.
    With -AfterRestore it also compares the Administration Server certificate thumbprint and
    checks the kladminserver service and port 13000.
    Output: one row per check with MATCH / DIFFERENT / MISSING and a note on impact.

.EXAMPLE
    .\Test-KscRestoreReadiness.ps1 -ManifestPath E:\KSCBackup\20261223-0200\kscbackup-manifest.json

.EXAMPLE
    .\Test-KscRestoreReadiness.ps1 -ManifestPath E:\KSCBackup\20261223-0200\kscbackup-manifest.json -AfterRestore

.NOTES
    Lab: ksc-lab-06-03-disaster-recovery-and-incident-timeline. Validation status: static review.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$ManifestPath,
    [switch]$AfterRestore,
    [string]$CertificatePath = (Join-Path -Path $env:ProgramData -ChildPath 'KasperskyLab\adminkit\1093\cert\klserver.cer')
)

$ErrorActionPreference = 'Stop'
$m = Get-Content -LiteralPath $ManifestPath -Raw | ConvertFrom-Json

$keys = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
$ksc = Get-ItemProperty -Path $keys -ErrorAction SilentlyContinue |
    Where-Object { $_.PSObject.Properties['DisplayName'] -and $_.DisplayName -like 'Kaspersky Security Center*Administration Server*' } |
    Select-Object -First 1
$sqlVersion = $null
if (Get-Command -Name sqlcmd -ErrorAction SilentlyContinue) {
    $sqlVersion = (& sqlcmd -S $m.SqlInstance -E -h -1 -W -Q "SET NOCOUNT ON; SELECT CAST(SERVERPROPERTY('ProductVersion') AS nvarchar(64)) + ' ' + CAST(SERVERPROPERTY('Edition') AS nvarchar(128))" 2>&1 | Select-Object -First 1)
}
$svc = Get-CimInstance -ClassName Win32_Service -Filter "Name='kladminserver'" -ErrorAction SilentlyContinue
$ip = (Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.PrefixOrigin -ne 'WellKnown' -and $_.IPAddress -notlike '169.254.*' } | Select-Object -First 1).IPAddress

$current = [ordered]@{
    ComputerName   = $env:COMPUTERNAME
    Fqdn           = [System.Net.Dns]::GetHostEntry($env:COMPUTERNAME).HostName
    IPv4           = $ip
    KscVersion     = if ($ksc) { $ksc.DisplayVersion } else { $null }
    SqlVersion     = $sqlVersion
    ServiceAccount = if ($svc) { $svc.StartName } else { $null }
}
$impact = @{
    ComputerName   = 'Agents and consoles use the name; a different name needs DNS alias or klmover on every agent'
    Fqdn           = 'Agents store the FQDN chosen at installation'
    IPv4           = 'Only matters if agents or firewalls use the address'
    KscVersion     = 'Restore is supported onto the same or a later KSC version (same or later patch), not an older one'
    SqlVersion     = 'Restore onto an older SQL Server version can fail'
    ServiceAccount = 'Account needs the same DBMS rights'
}

foreach ($k in $current.Keys) {
    $expected = $m.$k
    $actual = $current[$k]
    $status = if ($null -eq $actual) { 'MISSING' } elseif ("$expected" -ieq "$actual") { 'MATCH' } else { 'DIFFERENT' }
    if ($k -eq 'KscVersion' -and $status -eq 'DIFFERENT') {
        $ev = $null; $av = $null
        if ([version]::TryParse("$expected", [ref]$ev) -and [version]::TryParse("$actual", [ref]$av)) {
            $status = if ($av -gt $ev) { 'NEWER (supported)' } else { 'OLDER (not supported)' }
        }
    }
    [pscustomobject]@{ Check = $k; Expected = $expected; Actual = $actual; Status = $status; Impact = $impact[$k] }
}

if ($AfterRestore) {
    $thumb = if (Test-Path -LiteralPath $CertificatePath) {
        [System.Security.Cryptography.X509Certificates.X509Certificate2]::new($CertificatePath).Thumbprint
    }
    [pscustomobject]@{
        Check    = 'CertificateThumbprint'
        Expected = $m.CertificateThumbprint
        Actual   = $thumb
        Status   = if ($thumb -and $thumb -eq $m.CertificateThumbprint) { 'MATCH' } elseif ($thumb) { 'DIFFERENT' } else { 'MISSING' }
        Impact   = 'Agents trust the old certificate; a new one breaks every agent connection'
    }
    $listen = [bool](Get-NetTCPConnection -LocalPort 13000 -State Listen -ErrorAction SilentlyContinue)
    [pscustomobject]@{
        Check    = 'kladminserver / TCP 13000'
        Expected = 'Running / listening'
        Actual   = '{0} / {1}' -f $(if ($svc) { $svc.State } else { 'missing' }), $(if ($listen) { 'listening' } else { 'not listening' })
        Status   = if ($svc -and $svc.State -eq 'Running' -and $listen) { 'MATCH' } else { 'DIFFERENT' }
        Impact   = 'Server must run and accept agents'
    }
}
