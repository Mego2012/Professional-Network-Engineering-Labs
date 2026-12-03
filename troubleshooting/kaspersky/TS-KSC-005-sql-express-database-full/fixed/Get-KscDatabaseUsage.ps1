<#
.SYNOPSIS
    Reports allocated vs used space of the KSC database and its largest tables, to size event
    retention and to watch the SQL Server Express 10 GB limit.

.DESCRIPTION
    Read-only. Connects with Windows authentication (System.Data.SqlClient, Windows PowerShell
    5.1) and returns:
      * Edition and whether the instance is Express (EngineEdition 4)
      * Data file size, space used inside the data files, log size
      * The largest tables by reserved space (KSC schema names differ between versions; use
        them only to see where growth comes from - usually event tables)
    It does NOT delete or shrink anything. Reduce event storage in KSC (Administration Server
    properties > Events repository) and let the Administration Server purge events itself;
    direct DELETE statements against the KSC database are not supported.

.PARAMETER SqlServerInstance
    SQL Server instance hosting the KSC database.

.PARAMETER DatabaseName
    KSC database name.

.PARAMETER Top
    Number of tables to list.

.EXAMPLE
    .\Get-KscDatabaseUsage.ps1

.EXAMPLE
    .\Get-KscDatabaseUsage.ps1 -SqlServerInstance 'SQL01' -DatabaseName KAV -Top 5

.NOTES
    Ticket: TS-KSC-005. Validation status: static review.
#>
[CmdletBinding()]
param(
    [string]$SqlServerInstance = 'KSC01\KSCSQL',
    [ValidatePattern('^[A-Za-z0-9_]+$')]
    [string]$DatabaseName = 'KAV',
    [ValidateRange(1, 50)]
    [int]$Top = 10
)

$ErrorActionPreference = 'Stop'

function Invoke-ReadQuery {
    param([System.Data.SqlClient.SqlConnection]$Connection, [string]$Query)
    $cmd = $Connection.CreateCommand()
    $cmd.CommandText = $Query
    $cmd.CommandTimeout = 120
    $table = [System.Data.DataTable]::new()
    $adapter = [System.Data.SqlClient.SqlDataAdapter]::new($cmd)
    $null = $adapter.Fill($table)
    $table
}

$conn = [System.Data.SqlClient.SqlConnection]::new(
    "Server=$SqlServerInstance;Database=$DatabaseName;Integrated Security=True;Connect Timeout=10;Application Intent=ReadOnly")
try {
    $conn.Open()

    $summary = Invoke-ReadQuery -Connection $conn -Query @"
SELECT CAST(SERVERPROPERTY('Edition') AS nvarchar(128)) AS Edition,
       CAST(SERVERPROPERTY('EngineEdition') AS int)     AS EngineEdition,
       CAST(SUM(CASE WHEN type = 0 THEN size END) * 8 / 1024.0 AS decimal(12,1)) AS DataFileMB,
       CAST(SUM(CASE WHEN type = 0 THEN FILEPROPERTY(name, 'SpaceUsed') END) * 8 / 1024.0 AS decimal(12,1)) AS DataUsedMB,
       CAST(SUM(CASE WHEN type = 1 THEN size END) * 8 / 1024.0 AS decimal(12,1)) AS LogFileMB
FROM sys.database_files;
"@
    $s = $summary.Rows[0]
    $isExpress = [int]$s.EngineEdition -eq 4
    [pscustomobject]@{
        Instance          = $SqlServerInstance
        Database          = $DatabaseName
        Edition           = $s.Edition
        DataFileMB        = $s.DataFileMB
        DataUsedMB        = $s.DataUsedMB
        LogFileMB         = $s.LogFileMB
        ExpressLimitUsage = if ($isExpress) { '{0:N1} % of 10240 MB (file size)' -f (100 * [double]$s.DataFileMB / 10240) } else { 'not Express' }
    } | Format-List | Out-String | Write-Output

    $tables = Invoke-ReadQuery -Connection $conn -Query @"
SELECT TOP ($Top)
       s.name + '.' + t.name AS TableName,
       SUM(CASE WHEN ps.index_id IN (0,1) THEN ps.row_count ELSE 0 END) AS RowCnt,
       CAST(SUM(ps.reserved_page_count) * 8 / 1024.0 AS decimal(12,1)) AS ReservedMB
FROM sys.dm_db_partition_stats ps
JOIN sys.tables t  ON t.object_id = ps.object_id
JOIN sys.schemas s ON s.schema_id = t.schema_id
GROUP BY s.name, t.name
ORDER BY ReservedMB DESC;
"@
    Write-Output "Largest $Top tables:"
    $tables | Format-Table -AutoSize | Out-String -Width 200 | Write-Output

    if ($isExpress -and [double]$s.DataFileMB -ge 0.8 * 10240) {
        Write-Warning 'Data file is at or above 80 % of the Express limit. Reduce event storage now and plan migration to a full SQL Server edition.'
    }
}
finally { $conn.Dispose() }
