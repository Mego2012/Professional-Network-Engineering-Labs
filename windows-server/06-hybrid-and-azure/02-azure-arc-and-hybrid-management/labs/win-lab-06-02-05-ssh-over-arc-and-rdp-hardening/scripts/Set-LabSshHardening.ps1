<#
.SYNOPSIS
    Hardens C:\ProgramData\ssh\sshd_config with a backup, a syntax test and automatic rollback.

.DESCRIPTION
    Task 1 of lab win-lab-06-02-05-ssh-over-arc-and-rdp-hardening. Run elevated on SRV-ARC01.
    Sets the global directives below (before the first Match block - directives after a Match line apply only to that
    block), keeps the default 'Match Group administrators' block, runs 'sshd -t' and restores the backup if the test
    fails. -Restore puts back the most recent backup.
        PubkeyAuthentication yes
        PasswordAuthentication no
        AllowGroups <groups, lower case>
        LogLevel VERBOSE
        Subsystem powershell c:/progra~1/powershell/7/pwsh.exe -sshs -nologo   (only if PowerShell 7 is installed)

.PARAMETER AllowGroups
    Groups allowed to log on, in lower-case domain\group form. Default: corp\gg-ssh-admins corp\gg-server-support.

.PARAMETER Restore
    Restore the latest backup and restart sshd.

.EXAMPLE
    .\Set-LabSshHardening.ps1 -WhatIf

.NOTES
    Lab: win-lab-06-02-05-ssh-over-arc-and-rdp-hardening. Validation status: static review - not executed.
    Keep a console or RDP session open while changing sshd: a mistake must not lock you out.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string[]]$AllowGroups = @('corp\gg-ssh-admins', 'corp\gg-server-support'),

    [switch]$Restore
)

$ErrorActionPreference = 'Stop'
$config = Join-Path $env:ProgramData 'ssh\sshd_config'
$sshd = Join-Path $env:SystemRoot 'System32\OpenSSH\sshd.exe'

if ($Restore) {
    $latest = Get-ChildItem "$config.bak-*" | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if (-not $latest) { throw 'No backup found.' }
    if ($PSCmdlet.ShouldProcess($config, "Restore $($latest.Name)")) { Copy-Item $latest.FullName $config -Force; Restart-Service sshd }
    return
}

$settings = [ordered]@{
    PubkeyAuthentication   = 'yes'
    PasswordAuthentication = 'no'
    AllowGroups            = ($AllowGroups | ForEach-Object { $_.ToLowerInvariant() }) -join ' '
    LogLevel               = 'VERBOSE'
}
$pwsh = Join-Path $env:ProgramFiles 'PowerShell\7\pwsh.exe'
$subsystem = if (Test-Path $pwsh) { 'Subsystem powershell c:/progra~1/powershell/7/pwsh.exe -sshs -nologo' } else { $null }
if (-not $subsystem) { Write-Warning 'PowerShell 7 not found - the powershell subsystem is not added.' }

$lines = Get-Content $config
$firstMatch = ($lines | Select-String -Pattern '^\s*Match\s' | Select-Object -First 1).LineNumber
if (-not $firstMatch) { $firstMatch = $lines.Count + 1 }
$head = $lines[0..($firstMatch - 2)] | Where-Object {
    $line = $_
    -not ($settings.Keys | Where-Object { $line -match "^\s*$_\s" }) -and -not ($subsystem -and $line -match '^\s*Subsystem\s+powershell\s')
}
$tail = if ($firstMatch -le $lines.Count) { $lines[($firstMatch - 1)..($lines.Count - 1)] } else { @() }
$new = @($head) + '' + '# --- Lab 06-02-05 hardening ---' + ($settings.GetEnumerator() | ForEach-Object { "$($_.Key) $($_.Value)" })
if ($subsystem) { $new += $subsystem }
$new += '' ; $new += $tail

if ($PSCmdlet.ShouldProcess($config, 'Write hardened configuration, test and restart sshd')) {
    $backup = "$config.bak-$(Get-Date -Format yyyyMMddHHmmss)"
    Copy-Item $config $backup
    Set-Content -Path $config -Value $new -Encoding ascii
    & $sshd -t
    if ($LASTEXITCODE -ne 0) {
        Copy-Item $backup $config -Force
        throw "sshd -t failed - original configuration restored from $backup."
    }
    Restart-Service sshd
    Write-Output "Applied. Backup: $backup"
}
Get-Content $config | Select-String -Pattern '^(PubkeyAuthentication|PasswordAuthentication|AllowGroups|LogLevel|Subsystem|Match)'
