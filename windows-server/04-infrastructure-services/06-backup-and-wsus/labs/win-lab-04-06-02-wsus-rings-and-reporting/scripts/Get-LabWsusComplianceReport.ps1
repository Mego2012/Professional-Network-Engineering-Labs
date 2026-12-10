#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Produces a per-computer update compliance report (CSV + HTML) and a stale-client list from WSUS.

.DESCRIPTION
    For every computer group (or the groups given in -Group) the script calls
    IUpdateServer.GetSummariesPerComputerTarget for approved updates and reports per computer:
    Installed, Needed (NotInstalled + Downloaded), PendingReboot, Failed, Unknown, compliance % and
    the last status report time. Computers that have not reported for -StaleDays are flagged.
    The only writes are the report files (ShouldProcess).

.PARAMETER Group
    Computer groups. Default: all groups except 'All Computers'.

.PARAMETER StaleDays
    Days without a status report before a client is flagged. Default 7.

.PARAMETER OutputFolder
    Report folder. Default C:\Reports\WSUS.

.EXAMPLE
    .\Get-LabWsusComplianceReport.ps1 -StaleDays 3 -WhatIf

.NOTES
    Lab: win-lab-04-06-02-wsus-rings-and-reporting. Static review only - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string[]]$Group,
    [ValidateRange(1, 365)][int]$StaleDays = 7,
    [ValidatePattern('^[A-Za-z]:\\')][string]$OutputFolder = 'C:\Reports\WSUS'
)

$ErrorActionPreference = 'Stop'
Import-Module UpdateServices
$wsus = Get-WsusServer
$ns = 'Microsoft.UpdateServices.Administration'

$groups = $wsus.GetComputerTargetGroups() | Where-Object { $_.Name -ne 'All Computers' }
if ($Group) { $groups = $groups | Where-Object Name -in $Group }

$updateScope = New-Object "$ns.UpdateScope"
$updateScope.ApprovedStates = [Microsoft.UpdateServices.Administration.ApprovedStates]::LatestRevisionApproved

$rows = foreach ($g in $groups) {
    $computerScope = New-Object "$ns.ComputerTargetScope"
    [void]$computerScope.ComputerTargetGroups.Add($g)
    foreach ($s in $wsus.GetSummariesPerComputerTarget($updateScope, $computerScope)) {
        $ct = $wsus.GetComputerTarget($s.ComputerTargetId)
        $needed = $s.NotInstalledCount + $s.DownloadedCount
        $total = $needed + $s.InstalledCount + $s.InstalledPendingRebootCount + $s.FailedCount
        [pscustomobject]@{
            Group          = $g.Name
            Computer       = $ct.FullDomainName
            Installed      = $s.InstalledCount
            Needed         = $needed
            PendingReboot  = $s.InstalledPendingRebootCount
            Failed         = $s.FailedCount
            Unknown        = $s.UnknownCount
            CompliancePct  = if ($total) { [math]::Round(100 * $s.InstalledCount / $total, 1) } else { 100 }
            LastReported   = $ct.LastReportedStatusTime
            Stale          = $ct.LastReportedStatusTime -lt (Get-Date).AddDays(-$StaleDays)
        }
    }
}

$rows | Sort-Object Group, Computer | Format-Table -AutoSize
if ($PSCmdlet.ShouldProcess($OutputFolder, 'Write compliance CSV and HTML')) {
    New-Item -Path $OutputFolder -ItemType Directory -Force | Out-Null
    $stamp = Get-Date -Format 'yyyyMMdd'
    $rows | Export-Csv -Path (Join-Path $OutputFolder "compliance-$stamp.csv") -NoTypeInformation
    $rows | ConvertTo-Html -Title "WSUS compliance $stamp" -PreContent "<h1>WSUS compliance $stamp</h1>" |
        Out-File -FilePath (Join-Path $OutputFolder "compliance-$stamp.html") -Encoding utf8
}
