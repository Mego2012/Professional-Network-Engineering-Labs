<#
.SYNOPSIS
    Read-only health check for a Kaspersky Security Center Administration Server host.

.DESCRIPTION
    Returns one object per check with Status OK / WARN / FAIL:
      * Administration Server (kladminserver) and Network Agent (klnagent) services
      * Free space on the listed drives (database, shared folder, backup)
      * SQL Server edition and KSC database data-file size; for Express editions the size is
        compared with the 10 GB per-database limit (data files only, log excluded)
      * Age of the newest file in the backup folder
    The database query uses Windows authentication through System.Data.SqlClient
    (Windows PowerShell 5.1). Run as an account with VIEW DATABASE STATE / db access, for
    example a member of the KSC administrators group that has SQL rights.

.PARAMETER SqlServerInstance
    SQL Server instance (server\instance).

.PARAMETER DatabaseName
    KSC database name (setup default KAV).

.PARAMETER Drive
    Drive letters to check.

.PARAMETER BackupFolder
    Folder where klbackup / the backup task writes.

.PARAMETER WarnPercent
    Database usage of the Express limit that raises WARN (FAIL at 95 %).

.EXAMPLE
    .\Test-KscServerHealth.ps1 | Format-Table -AutoSize

.EXAMPLE
    .\Test-KscServerHealth.ps1 -BackupFolder '\\DC01.corp.example.com\KSCBackup$' | Where-Object Status -ne 'OK'

.NOTES
    Lab: ksc-lab-06-01-backup-monitoring-and-siem. Validation status: static review.
#>
[CmdletBinding()]
param(
    [string]$SqlServerInstance = 'KSC01\KSCSQL',
    [ValidatePattern('^[A-Za-z0-9_]+$')]
    [string]$DatabaseName = 'KAV',
    [string[]]$Drive = @('C', 'D'),
    [string]$BackupFolder = 'D:\KSCBackup',
    [ValidateRange(10, 94)]
    [int]$WarnPercent = 80,
    [ValidateRange(1, 720)]
    [int]$MaxBackupAgeHours = 26
)

$ErrorActionPreference = 'Stop'

function New-Check {
    param([string]$Check, [ValidateSet('OK', 'WARN', 'FAIL')][string]$Status, [string]$Detail)
    [pscustomobject]@{ Check = $Check; Status = $Status; Detail = $Detail }
}

# Services
foreach ($n in 'kladminserver', 'klnagent') {
    $s = Get-Service -Name $n -ErrorAction SilentlyContinue
    if (-not $s) { New-Check "Service $n" 'FAIL' 'not installed' }
    elseif ($s.Status -ne 'Running') { New-Check "Service $n" 'FAIL' "$($s.Status)" }
    else { New-Check "Service $n" 'OK' 'Running' }
}

# Disks
foreach ($d in $Drive) {
    $v = Get-Volume -DriveLetter $d -ErrorAction SilentlyContinue
    if (-not $v) { New-Check "Drive ${d}:" 'WARN' 'not found'; continue }
    $pct = [math]::Round(100 * $v.SizeRemaining / $v.Size, 1)
    $st = if ($pct -lt 10) { 'FAIL' } elseif ($pct -lt 20) { 'WARN' } else { 'OK' }
    New-Check "Drive ${d}: free" $st ('{0}% free ({1:N1} GB)' -f $pct, ($v.SizeRemaining / 1GB))
}

# Database
$conn = $null
try {
    $cs = "Server=$SqlServerInstance;Database=master;Integrated Security=True;Connect Timeout=10"
    $conn = [System.Data.SqlClient.SqlConnection]::new($cs)
    $conn.Open()
    $cmd = $conn.CreateCommand()
    $cmd.CommandText = @"
SELECT CAST(SERVERPROPERTY('Edition') AS nvarchar(128)) AS Edition,
       CAST(SERVERPROPERTY('EngineEdition') AS int) AS EngineEdition,
       CAST(SERVERPROPERTY('ProductVersion') AS nvarchar(64)) AS Version,
       (SELECT CAST(SUM(CAST(size AS bigint)) * 8 / 1024.0 AS decimal(12,1))
          FROM sys.master_files WHERE database_id = DB_ID(@db) AND type = 0) AS DataMB,
       (SELECT CAST(SUM(CAST(size AS bigint)) * 8 / 1024.0 AS decimal(12,1))
          FROM sys.master_files WHERE database_id = DB_ID(@db) AND type = 1) AS LogMB
"@
    $null = $cmd.Parameters.AddWithValue('@db', $DatabaseName)
    $r = $cmd.ExecuteReader()
    $null = $r.Read()
    $edition = $r['Edition']; $engine = [int]$r['EngineEdition']; $ver = $r['Version']
    $dataMB = if ($r['DataMB'] -is [DBNull]) { $null } else { [double]$r['DataMB'] }
    $logMB = if ($r['LogMB'] -is [DBNull]) { $null } else { [double]$r['LogMB'] }
    $r.Close()

    New-Check 'SQL Server' 'OK' "$edition $ver"
    if ($null -eq $dataMB) {
        New-Check "Database $DatabaseName" 'FAIL' 'database not found'
    }
    elseif ($engine -eq 4) {
        $pct = [math]::Round(100 * $dataMB / 10240, 1)
        $st = if ($pct -ge 95) { 'FAIL' } elseif ($pct -ge $WarnPercent) { 'WARN' } else { 'OK' }
        New-Check "Database $DatabaseName (Express)" $st ('data {0:N0} MB = {1}% of 10 GB limit; log {2:N0} MB' -f $dataMB, $pct, $logMB)
    }
    else {
        New-Check "Database $DatabaseName" 'OK' ('data {0:N0} MB; log {1:N0} MB' -f $dataMB, $logMB)
    }
}
catch { New-Check 'SQL Server' 'FAIL' $_.Exception.Message }
finally { if ($conn) { $conn.Dispose() } }

# Backup age
if (Test-Path -LiteralPath $BackupFolder) {
    $newest = Get-ChildItem -LiteralPath $BackupFolder -Recurse -File -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if (-not $newest) { New-Check 'Last backup' 'FAIL' "no files in $BackupFolder" }
    else {
        $age = [math]::Round(((Get-Date) - $newest.LastWriteTime).TotalHours, 1)
        $st = if ($age -gt $MaxBackupAgeHours) { 'FAIL' } else { 'OK' }
        New-Check 'Last backup' $st "$age h old ($($newest.LastWriteTime))"
    }
}
else { New-Check 'Last backup' 'FAIL' "folder $BackupFolder not reachable" }
