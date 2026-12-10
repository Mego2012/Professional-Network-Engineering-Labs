<#
.SYNOPSIS
    Discovers servers in AD, collects a CIM inventory and writes CSV + HTML reports with retention.

.DESCRIPTION
    Implements Tasks 3-5 of lab win-lab-01-02-02-cim-inventory-reporting. Designed to run unattended
    (scheduled task under gMSA CORP\gmsaReport$):
      1. Get-ADComputer: enabled computers whose OperatingSystem matches '*Server*' under -SearchBase
      2. Get-LabCimInventory (LabReporting.psm1) with DCOM fallback
      3. Writes Inventory-<date>.csv and Inventory-<date>.html to -OutputPath
      4. Deletes reports older than -RetentionDays
      5. Writes an Application event (source LabReporting): 1000 = OK, 1001 = warnings/unreachable
    All writes honour -WhatIf.

.PARAMETER SearchBase
    AD container to search. Default: the domain root.

.PARAMETER OutputPath
    Report folder. Default C:\Reports\Inventory

.PARAMETER RetentionDays
    Days of reports to keep. Default 14.

.EXAMPLE
    .\Invoke-LabDailyReport.ps1 -WhatIf

.NOTES
    Lab: win-lab-01-02-02-cim-inventory-reporting. Validation status: static review - not executed.
    Requires the ActiveDirectory module (RSAT-AD-PowerShell). Register the event source once as admin:
    New-EventLog -LogName Application -Source LabReporting
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$SearchBase,

    [ValidateNotNullOrEmpty()]
    [string]$OutputPath = 'C:\Reports\Inventory',

    [ValidateRange(1, 365)]
    [int]$RetentionDays = 14
)

$ErrorActionPreference = 'Stop'
Import-Module ActiveDirectory
Import-Module (Join-Path -Path $PSScriptRoot -ChildPath 'LabReporting.psm1') -Force

$adParams = @{ Filter = "Enabled -eq 'True' -and OperatingSystem -like '*Server*'"; Properties = 'DNSHostName', 'OperatingSystem' }
if ($SearchBase) { $adParams.SearchBase = $SearchBase }
$targets = Get-ADComputer @adParams | Where-Object DNSHostName | Sort-Object DNSHostName
Write-Verbose ("{0} server(s) found in AD" -f @($targets).Count)

$inventory = $targets | Get-LabCimInventory -AllowDcomFallback
$stamp = Get-Date -Format 'yyyyMMdd-HHmm'
$csv = Join-Path -Path $OutputPath -ChildPath "Inventory-$stamp.csv"
$html = Join-Path -Path $OutputPath -ChildPath "Inventory-$stamp.html"

if ($PSCmdlet.ShouldProcess($OutputPath, "Write $csv and $html")) {
    $null = New-Item -Path $OutputPath -ItemType Directory -Force
    $inventory | Export-Csv -Path $csv -NoTypeInformation
    $inventory | ConvertTo-LabHtmlReport | Set-Content -Path $html -Encoding UTF8
}

$old = Get-ChildItem -Path $OutputPath -Filter 'Inventory-*' -File -ErrorAction SilentlyContinue |
    Where-Object LastWriteTime -LT (Get-Date).AddDays(-$RetentionDays)
foreach ($f in $old) {
    if ($PSCmdlet.ShouldProcess($f.FullName, 'Remove report older than retention')) { Remove-Item -Path $f.FullName }
}

$bad = @($inventory | Where-Object Status -NE 'OK')
$eventId = if ($bad) { 1001 } else { 1000 }
$msg = "Inventory of {0} server(s): {1} not OK ({2}). Report: {3}" -f @($inventory).Count, $bad.Count, ($bad.ComputerName -join ', '), $html
if ([System.Diagnostics.EventLog]::SourceExists('LabReporting') -and $PSCmdlet.ShouldProcess('Application log', "Write event $eventId")) {
    Write-EventLog -LogName Application -Source LabReporting -EventId $eventId -EntryType ($(if ($bad) { 'Warning' } else { 'Information' })) -Message $msg
}
$inventory | Select-Object ComputerName, Protocol, Status, CFreePct, UptimeDays, StoppedAutoServices
Write-Output $msg
