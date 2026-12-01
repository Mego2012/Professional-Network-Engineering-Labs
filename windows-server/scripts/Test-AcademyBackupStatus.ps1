<#
.SYNOPSIS
    Checks Windows Server Backup status and the age of the last successful backup.

.DESCRIPTION
    For each computer, remotely reads Get-WBSummary (last successful backup, last result,
    next scheduled backup, number of versions) and the last N jobs from Get-WBJob -Previous.
    If the WindowsServerBackup module is missing on the target, the Microsoft-Windows-Backup
    event log is used instead (event 4 = success, event 5 = failure).
    The age of the last success is rated against -WarningHours / -CriticalHours. Results go
    to the pipeline and to a CSV file; -FailOnCritical makes the script exit with code 2 when
    any computer is Critical (useful for a scheduled task or monitoring agent).

.PARAMETER ComputerName
    Computers to check.

.PARAMETER WarningHours
    Age in hours at which the status becomes Warning (default 26: one missed daily run window).

.PARAMETER CriticalHours
    Age in hours at which the status becomes Critical (default 50).

.PARAMETER JobHistory
    Number of previous jobs to read (1-20).

.PARAMETER Credential
    Optional alternate credentials.

.PARAMETER CsvPath
    Result CSV. Default: reports\BackupStatus-<timestamp>.csv next to the script.

.PARAMETER FailOnCritical
    Exit with code 2 if any computer is Critical.

.EXAMPLE
    .\Test-AcademyBackupStatus.ps1 -ComputerName DC01, DC02 -WhatIf

.EXAMPLE
    .\Test-AcademyBackupStatus.ps1 -ComputerName (Get-Content .\sample-data\servers.txt) -WarningHours 30 -CriticalHours 54 -FailOnCritical

.NOTES
    Requires WinRM and administrative rights (Get-WBSummary needs Backup Operators or
    Administrators). Read-only; -WhatIf skips writing the CSV file.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [ValidatePattern('^[A-Za-z0-9.-]{1,253}$')]
    [string[]]$ComputerName = @($env:COMPUTERNAME),

    [Parameter()]
    [ValidateRange(1, 8760)]
    [int]$WarningHours = 26,

    [Parameter()]
    [ValidateRange(1, 8760)]
    [int]$CriticalHours = 50,

    [Parameter()]
    [ValidateRange(1, 20)]
    [int]$JobHistory = 5,

    [Parameter()]
    [System.Management.Automation.PSCredential]
    [System.Management.Automation.Credential()]
    $Credential = [System.Management.Automation.PSCredential]::Empty,

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$CsvPath = (Join-Path -Path (Join-Path -Path $PSScriptRoot -ChildPath 'reports') -ChildPath ('BackupStatus-{0:yyyyMMdd-HHmmss}.csv' -f (Get-Date))),

    [Parameter()]
    [switch]$FailOnCritical
)

Import-Module -Name (Join-Path -Path $PSScriptRoot -ChildPath 'AcademyCommon.psm1') -Force -ErrorAction Stop

if ($CriticalHours -lt $WarningHours) {
    Write-Error -Message 'CriticalHours must be greater than or equal to WarningHours.'
    exit 1
}

$remoteParams = @{}
if ($Credential -ne [System.Management.Automation.PSCredential]::Empty) { $remoteParams.Credential = $Credential }

$collector = {
    param([int]$History)
    $data = [ordered]@{ Source = $null; LastSuccess = $null; LastResultHR = $null; NextBackup = $null; Versions = $null; RecentFailures = 0; LastError = $null }
    if (Get-Module -ListAvailable -Name WindowsServerBackup) {
        Import-Module -Name WindowsServerBackup
        $summary = Get-WBSummary
        $data.Source = 'Get-WBSummary'
        $data.LastSuccess = $summary.LastSuccessfulBackupTime
        $data.LastResultHR = $summary.LastBackupResultHR
        $data.NextBackup = $summary.NextBackupTime
        $data.Versions = $summary.NumberOfVersions
        $jobs = @(Get-WBJob -Previous $History)
        $failed = @($jobs | Where-Object -FilterScript { $_.HResult -ne 0 })
        $data.RecentFailures = $failed.Count
        if ($failed.Count -gt 0) { $data.LastError = $failed[0].ErrorDescription }
    }
    else {
        $data.Source = 'EventLog'
        $success = Get-WinEvent -FilterHashtable @{ LogName = 'Microsoft-Windows-Backup'; Id = 4 } -MaxEvents 1 -ErrorAction SilentlyContinue
        if ($success) { $data.LastSuccess = $success.TimeCreated }
        $failures = @(Get-WinEvent -FilterHashtable @{ LogName = 'Microsoft-Windows-Backup'; Id = 5 } -MaxEvents $History -ErrorAction SilentlyContinue)
        $data.RecentFailures = $failures.Count
        if ($failures.Count -gt 0) { $data.LastError = $failures[0].Message }
    }
    [pscustomobject]$data
}

$results = foreach ($computer in $ComputerName) {
    try {
        $raw = Invoke-Command -ComputerName $computer -ScriptBlock $collector -ArgumentList $JobHistory -ErrorAction Stop @remoteParams
        $lastSuccess = if ($raw.LastSuccess) { [datetime]$raw.LastSuccess } else { $null }
        $age = Get-AcademyBackupAgeStatus -LastSuccess $lastSuccess -WarningHours $WarningHours -CriticalHours $CriticalHours
        $status = $age.Status
        if ($status -eq 'OK' -and $raw.RecentFailures -gt 0) { $status = 'Warning' }
        [pscustomobject]@{
            ComputerName   = $computer
            Status         = $status
            LastSuccess    = $lastSuccess
            AgeHours       = $age.AgeHours
            RecentFailures = $raw.RecentFailures
            LastError      = $raw.LastError
            NextBackup     = $raw.NextBackup
            Versions       = $raw.Versions
            Source         = $raw.Source
        }
    }
    catch {
        [pscustomobject]@{
            ComputerName = $computer; Status = 'Critical'; LastSuccess = $null; AgeHours = $null; RecentFailures = $null
            LastError = "Unreachable: $($_.Exception.Message)"; NextBackup = $null; Versions = $null; Source = 'None'
        }
    }
}

foreach ($r in $results) {
    if ($r.Status -ne 'OK') {
        Write-Warning -Message "$($r.ComputerName): backup status $($r.Status) (age $($r.AgeHours) h, failures $($r.RecentFailures))"
    }
}

if ($PSCmdlet.ShouldProcess($CsvPath, 'Write backup status CSV')) {
    try {
        New-Item -Path (Split-Path -Path $CsvPath -Parent) -ItemType Directory -Force | Out-Null
        $results | Export-Csv -Path $CsvPath -NoTypeInformation -Encoding UTF8
    }
    catch {
        Write-Error -Message "Could not write ${CsvPath}: $($_.Exception.Message)"
    }
}

$results
if ($FailOnCritical -and @($results | Where-Object -FilterScript { $_.Status -eq 'Critical' }).Count -gt 0) {
    exit 2
}
