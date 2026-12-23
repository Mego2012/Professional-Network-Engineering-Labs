<#
.SYNOPSIS
    Pre-update checklist for installing a Kaspersky Security Center patch or upgrade on the
    Administration Server (KSC for Windows): installed version, services, free space, database
    size and edition, age of the newest backup, and pending reboot.

.DESCRIPTION
    Read-only. Prints one row per check with OK / WARN / FAIL and the observed value. It does
    not download or install anything. Compare InstalledVersion with the target build in the
    release notes and confirm the supported upgrade path there.

.PARAMETER BackupFolder
    Folder that holds klbackup output (Lab 06-01).

.PARAMETER MaxBackupAgeHours
    Newest backup must be younger than this.

.PARAMETER SqlInstance
    SQL Server instance of the KSC database (for size; skipped if sqlcmd is missing).

.EXAMPLE
    .\Test-KscUpgradeReadiness.ps1 -BackupFolder D:\KSCBackup | Format-Table -AutoSize

.NOTES
    Lab: ksc-lab-06-02-device-status-notifications-and-maintenance. Validation status: static review.
#>
[CmdletBinding()]
param(
    [string]$BackupFolder = 'D:\KSCBackup',
    [ValidateRange(1, 720)]
    [int]$MaxBackupAgeHours = 24,
    [string]$SqlInstance = '.\KSCSQL',
    [string]$DatabaseName = 'KAV'
)

$ErrorActionPreference = 'Stop'

function New-Row([string]$Check, [string]$Status, [string]$Value) {
    [pscustomobject]@{ Check = $Check; Status = $Status; Value = $Value }
}

$keys = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
$ksc = Get-ItemProperty -Path $keys -ErrorAction SilentlyContinue |
    Where-Object { $_.PSObject.Properties['DisplayName'] -and $_.DisplayName -like 'Kaspersky Security Center*Administration Server*' } |
    Select-Object -First 1
if ($ksc) { New-Row 'InstalledVersion' 'OK' "$($ksc.DisplayName) $($ksc.DisplayVersion)" }
else { New-Row 'InstalledVersion' 'WARN' 'Administration Server entry not found in uninstall keys' }

foreach ($n in 'kladminserver', 'klnagent') {
    $s = Get-Service -Name $n -ErrorAction SilentlyContinue
    if ($s -and $s.Status -eq 'Running') { New-Row "Service $n" 'OK' 'Running' }
    else { New-Row "Service $n" 'FAIL' $(if ($s) { "$($s.Status)" } else { 'missing' }) }
}

foreach ($d in (Get-Volume | Where-Object { $_.DriveLetter -and $_.DriveType -eq 'Fixed' })) {
    $freeGb = [math]::Round($d.SizeRemaining / 1GB, 1)
    $status = if ($freeGb -lt 5) { 'FAIL' } elseif ($freeGb -lt 15) { 'WARN' } else { 'OK' }
    New-Row "Free space $($d.DriveLetter):" $status "$freeGb GB"
}

if (Get-Command -Name sqlcmd -ErrorAction SilentlyContinue) {
    $q = "SET NOCOUNT ON; SELECT CAST(SUM(size) * 8 / 1024 AS int) FROM sys.master_files WHERE database_id = DB_ID('$DatabaseName') AND type = 0; SELECT CAST(SERVERPROPERTY('Edition') AS nvarchar(128));"
    $res = & sqlcmd -S $SqlInstance -E -h -1 -W -Q $q 2>&1
    $sizeMb = ($res | Select-Object -First 1)
    $edition = ($res | Select-Object -Skip 1 -First 1)
    $status = if ($edition -match 'Express' -and [int]$sizeMb -gt 9000) { 'WARN' } else { 'OK' }
    New-Row 'Database size' $status "$sizeMb MB data ($edition)"
}
else { New-Row 'Database size' 'WARN' 'sqlcmd not found; check in SSMS' }

$newest = Get-ChildItem -LiteralPath $BackupFolder -Recurse -File -ErrorAction SilentlyContinue |
    Sort-Object -Property LastWriteTime -Descending | Select-Object -First 1
if (-not $newest) { New-Row 'Newest backup' 'FAIL' "no files in $BackupFolder" }
else {
    $age = [math]::Round(((Get-Date) - $newest.LastWriteTime).TotalHours, 1)
    New-Row 'Newest backup' $(if ($age -le $MaxBackupAgeHours) { 'OK' } else { 'FAIL' }) "$age h old ($($newest.Directory.Name))"
}

$pending = (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending') -or
           (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired')
New-Row 'Pending reboot' $(if ($pending) { 'FAIL' } else { 'OK' }) $(if ($pending) { 'restart before updating KSC' } else { 'none' })
