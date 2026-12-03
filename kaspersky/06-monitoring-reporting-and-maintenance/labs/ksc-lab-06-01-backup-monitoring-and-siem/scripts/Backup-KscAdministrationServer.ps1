<#
.SYNOPSIS
    Wraps the Kaspersky Security Center klbackup utility to back up the Administration Server
    with a backup password that is typed at a secure prompt and never stored.

.DESCRIPTION
    Two modes:
      * Interactive (default)  - starts klbackup without arguments. The utility's own wizard
                                 asks for the operation, folder and password. Safest option.
      * -NonInteractive        - runs klbackup's command-line mode with the backup folder
                                 (-path), an optional timestamped subfolder (-use_ts) and a log
                                 file (-logfile). The password is NOT put on the command line:
                                 when -password is omitted, klbackup asks for it itself
                                 (documented behaviour), so it never appears in the process list.
                                 -PasswordOnCommandLine restores the older, less safe behaviour
                                 for unattended runs (local administrators can read process
                                 command lines).
    Switch names follow the Kaspersky help topic "Data backup and recovery in silent mode"
    (klbackup, KSC 15.x / KSC Linux 16.x). They are parameters because syntax differs between
    versions and between the Windows and Linux editions: verify them in the help for your version.
    The Administration Server data backup includes the server certificate; -CertificateOnly
    (switch -cert_only, documented for KSC Linux 15.1+) backs up only the certificate.
    Supports -WhatIf / -Confirm.

.PARAMETER KlbackupPath
    Full path of klbackup.exe. Default: the usual KSC folder on 64-bit Windows; it differs for
    custom installations and between versions.

.PARAMETER Destination
    Backup folder (local or UNC). A timestamped subfolder is used when -UseTimestamp is set.

.PARAMETER NonInteractive
    Use the non-interactive command line instead of the wizard.

.PARAMETER CertificateOnly
    Back up only the Administration Server certificate (-cert_only). Check that your version supports it.

.PARAMETER PasswordOnCommandLine
    Pass the backup password with -password (prompted securely, but visible in the process
    list while klbackup runs). Default: klbackup prompts for the password itself.

.PARAMETER UseTimestamp
    Ask klbackup to create a timestamped subfolder.

.PARAMETER LogFile
    klbackup log file.

.EXAMPLE
    .\Backup-KscAdministrationServer.ps1 -WhatIf

.EXAMPLE
    .\Backup-KscAdministrationServer.ps1 -NonInteractive -Destination '\\DC01.corp.example.com\KSCBackup$' -UseTimestamp

.NOTES
    Lab: ksc-lab-06-01-backup-monitoring-and-siem. Validation status: static review.
    Restore uses klbackup in restore mode on a server with the same KSC version.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$KlbackupPath = (Join-Path -Path ${env:ProgramFiles(x86)} -ChildPath 'Kaspersky Lab\Kaspersky Security Center\klbackup.exe'),
    [string]$Destination = 'D:\KSCBackup',
    [switch]$NonInteractive,
    [switch]$CertificateOnly,
    [switch]$PasswordOnCommandLine,
    [switch]$UseTimestamp,
    [string]$LogFile = (Join-Path -Path $env:TEMP -ChildPath 'klbackup.log'),
    [string]$PathSwitch = '-path',
    [string]$CertificateSwitch = '-cert_only',
    [string]$TimestampSwitch = '-use_ts',
    [string]$PasswordSwitch = '-password',
    [string]$LogSwitch = '-logfile'
)

#Requires -RunAsAdministrator
$ErrorActionPreference = 'Stop'

if (-not (Test-Path -LiteralPath $KlbackupPath -PathType Leaf)) {
    throw "klbackup.exe not found at '$KlbackupPath'. Pass -KlbackupPath with the KSC installation folder."
}

if (-not $NonInteractive) {
    if ($PSCmdlet.ShouldProcess($KlbackupPath, 'Start klbackup interactive wizard')) {
        $p = Start-Process -FilePath $KlbackupPath -Wait -PassThru
        Write-Output "klbackup exited with code $($p.ExitCode)."
    }
    return
}

if (-not (Test-Path -LiteralPath $Destination)) {
    if ($PSCmdlet.ShouldProcess($Destination, 'Create backup folder')) {
        New-Item -Path $Destination -ItemType Directory | Out-Null
    }
}
$target = "klbackup to $Destination (certificate-only=$([bool]$CertificateOnly), timestamp=$([bool]$UseTimestamp))"
if (-not $PSCmdlet.ShouldProcess($env:COMPUTERNAME, $target)) { return }

$argList = [System.Collections.Generic.List[string]]::new()
$argList.Add($LogSwitch); $argList.Add("`"$LogFile`"")
$argList.Add($PathSwitch); $argList.Add("`"$Destination`"")
if ($UseTimestamp) { $argList.Add($TimestampSwitch) }
if ($CertificateOnly) { $argList.Add($CertificateSwitch) }

$started = Get-Date
if (-not $PasswordOnCommandLine) {
    Write-Output 'klbackup will now ask for the backup password. Keep it safe: it cannot be recovered.'
    $p = Start-Process -FilePath $KlbackupPath -ArgumentList $argList -Wait -PassThru -NoNewWindow
}
else {
    Write-Warning 'The password is passed on the command line and is visible in the process list while klbackup runs.'
    $pw1 = Read-Host -Prompt 'Backup password' -AsSecureString
    $pw2 = Read-Host -Prompt 'Confirm backup password' -AsSecureString
    $plain1 = [System.Net.NetworkCredential]::new('', $pw1).Password
    $plain2 = [System.Net.NetworkCredential]::new('', $pw2).Password
    try {
        if ($plain1 -cne $plain2) { throw 'Passwords do not match.' }
        if ($plain1.Length -lt 12) { throw 'Use at least 12 characters for the backup password.' }
        $argList.Add($PasswordSwitch); $argList.Add("`"$plain1`"")
        $p = Start-Process -FilePath $KlbackupPath -ArgumentList $argList -Wait -PassThru -NoNewWindow
    }
    finally {
        $plain1 = $null; $plain2 = $null; $argList = $null
        $pw1.Dispose(); $pw2.Dispose()
        [System.GC]::Collect()
    }
}

Write-Output "klbackup exit code: $($p.ExitCode) (duration $([int]((Get-Date) - $started).TotalSeconds) s)"
if (Test-Path -LiteralPath $LogFile) {
    Write-Output '--- last lines of klbackup log ---'
    Get-Content -LiteralPath $LogFile -Tail 15 | Write-Output
}
$newest = Get-ChildItem -LiteralPath $Destination -Recurse -File -ErrorAction SilentlyContinue |
    Where-Object LastWriteTime -GE $started | Measure-Object -Property Length -Sum
Write-Output ('Files written: {0}, total {1:N1} MB' -f $newest.Count, ($newest.Sum / 1MB))
if ($p.ExitCode -ne 0) { Write-Warning 'klbackup reported an error; read the log before relying on this backup.' }
