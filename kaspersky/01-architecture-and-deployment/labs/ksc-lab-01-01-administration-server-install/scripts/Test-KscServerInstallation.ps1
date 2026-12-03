<#
.SYNOPSIS
    Read-only post-installation check of a Kaspersky Security Center Administration Server.

.DESCRIPTION
    Run on KSC01 after setup and the Quick Start Wizard. Reports:
      * State of the Administration Server (kladminserver) and local Network Agent (klnagent)
        services, plus any other service whose display name contains "Kaspersky"
      * Which KSC ports are listening and which process owns them
      * The firewall rules in the "Kaspersky Security Center" group
      * The SQL Server service state and the size of the KSC database (optional, needs
        sqlcmd from the SQL Server command-line tools)
      * Optional TCP reachability from this host to a list of clients is NOT tested here;
        run Test-NetConnection KSC01 -Port 13000 on a client instead.
    Nothing is modified.

.PARAMETER SqlServerInstance
    SQL instance hosting the KSC database, as used by sqlcmd -S.

.PARAMETER DatabaseName
    KSC database name chosen during setup (setup suggests KAV).

.PARAMETER SkipDatabase
    Do not query SQL Server.

.EXAMPLE
    .\Test-KscServerInstallation.ps1

.EXAMPLE
    .\Test-KscServerInstallation.ps1 -SqlServerInstance 'KSC01\KSCSQL' -DatabaseName KAV

.NOTES
    Lab: ksc-lab-01-01-administration-server-install. Validation status: static review.
    Service names kladminserver and klnagent apply to KSC for Windows; confirm in services.msc.
#>
[CmdletBinding()]
param(
    [string]$SqlServerInstance = '.\KSCSQL',
    [ValidatePattern('^[A-Za-z0-9_]+$')]
    [string]$DatabaseName = 'KAV',
    [int[]]$Port = @(13000, 13291, 13299, 8060, 8061, 8080),
    [switch]$SkipDatabase
)

$ErrorActionPreference = 'Stop'

Write-Output '=== Services ==='
$names = @('kladminserver', 'klnagent')
$svc = foreach ($n in $names) {
    $s = Get-Service -Name $n -ErrorAction SilentlyContinue
    [pscustomobject]@{ Name = $n; DisplayName = $s.DisplayName; Status = if ($s) { $s.Status } else { 'NotInstalled' }; StartType = $s.StartType }
}
$other = Get-Service | Where-Object { $_.DisplayName -like '*Kaspersky*' -and $_.Name -notin $names } |
    Select-Object Name, DisplayName, Status, StartType
@($svc) + @($other) | Format-Table -AutoSize | Out-String -Width 200 | Write-Output

Write-Output '=== Listening ports ==='
$listen = Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue | Where-Object LocalPort -In $Port
$portReport = foreach ($p in $Port) {
    $c = $listen | Where-Object LocalPort -EQ $p | Select-Object -First 1
    [pscustomobject]@{
        Port      = $p
        Listening = [bool]$c
        Process   = if ($c) { (Get-Process -Id $c.OwningProcess -ErrorAction SilentlyContinue).ProcessName } else { '' }
    }
}
$portReport | Format-Table -AutoSize | Out-String | Write-Output

Write-Output '=== Firewall rules (group Kaspersky Security Center) ==='
$fw = Get-NetFirewallRule -Group 'Kaspersky Security Center' -ErrorAction SilentlyContinue
if ($fw) {
    $fw | Select-Object DisplayName, Enabled,
        @{ n = 'Port'; e = { ($_ | Get-NetFirewallPortFilter).LocalPort } } |
        Format-Table -AutoSize | Out-String | Write-Output
}
else {
    Write-Warning 'No rules in group "Kaspersky Security Center". Setup-created rules may use other names; check wf.msc.'
}

if (-not $SkipDatabase) {
    Write-Output '=== Database ==='
    $sqlcmd = Get-Command -Name sqlcmd.exe -ErrorAction SilentlyContinue
    if (-not $sqlcmd) {
        Write-Warning 'sqlcmd.exe not found; install the SQL Server command-line utilities or use -SkipDatabase.'
    }
    else {
        $query = "SET NOCOUNT ON; SELECT DB_NAME(database_id) AS db, CAST(SUM(size) * 8.0 / 1024 AS decimal(10,1)) AS size_mb " +
                 "FROM sys.master_files WHERE DB_NAME(database_id) = '$DatabaseName' GROUP BY database_id;"
        & $sqlcmd.Source -S $SqlServerInstance -E -h -1 -W -Q $query | Write-Output
        if ($LASTEXITCODE -ne 0) { Write-Warning "sqlcmd exit code $LASTEXITCODE" }
    }
}
