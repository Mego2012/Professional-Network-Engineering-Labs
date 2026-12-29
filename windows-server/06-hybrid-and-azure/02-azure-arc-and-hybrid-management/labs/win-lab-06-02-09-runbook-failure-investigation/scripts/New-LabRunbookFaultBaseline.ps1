<#
.SYNOPSIS
    Builds the known-good state for the runbook failure investigation: variable asset, published runbook and two
    hourly schedules (sandbox and hybrid worker).

.DESCRIPTION
    Task 1 of lab win-lab-06-02-09-runbook-failure-investigation. Run on the admin PC after Labs 06-02-03/06.
      * Automation variable ReportTagName = Owner (not encrypted - it is not a secret)
      * runbook Get-LabNightlyReport imported, verbose logging on, published
      * schedules report-cloud and report-hybrid (hourly, start in 10 minutes), linked with Days=7;
        report-hybrid runs on hwg-lab
      * a manual job in each place to prove the baseline

.EXAMPLE
    .\New-LabRunbookFaultBaseline.ps1 -WhatIf

.NOTES
    Lab: win-lab-06-02-09-runbook-failure-investigation. Validation status: static review - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateNotNullOrEmpty()]
    [string]$ResourceGroupName = 'rg-lab-automation',

    [ValidateNotNullOrEmpty()]
    [string]$AccountName = 'aa-lab-ops',

    [ValidateNotNullOrEmpty()]
    [string]$WorkerGroup = 'hwg-lab'
)

$ErrorActionPreference = 'Stop'
$common = @{ ResourceGroupName = $ResourceGroupName; AutomationAccountName = $AccountName }
$runbook = 'Get-LabNightlyReport'

if ($PSCmdlet.ShouldProcess('ReportTagName', 'Create variable asset')) {
    if (-not (Get-AzAutomationVariable @common -Name ReportTagName -ErrorAction SilentlyContinue)) {
        $null = New-AzAutomationVariable @common -Name ReportTagName -Value 'Owner' -Encrypted $false
    }
}
if ($PSCmdlet.ShouldProcess($runbook, 'Import and publish')) {
    $tmp = Join-Path ([IO.Path]::GetTempPath()) "$runbook.ps1"
    Copy-Item (Join-Path $PSScriptRoot "$runbook.runbook.ps1") $tmp -Force
    $null = Import-AzAutomationRunbook @common -Path $tmp -Name $runbook -Type PowerShell -LogVerbose $true -Force
    $null = Publish-AzAutomationRunbook @common -Name $runbook
}
foreach ($s in @(@{ Name = 'report-cloud'; RunOn = $null }, @{ Name = 'report-hybrid'; RunOn = $WorkerGroup })) {
    if ($PSCmdlet.ShouldProcess($s.Name, 'Create hourly schedule and link')) {
        if (-not (Get-AzAutomationSchedule @common -Name $s.Name -ErrorAction SilentlyContinue)) {
            $null = New-AzAutomationSchedule @common -Name $s.Name -StartTime (Get-Date).AddMinutes(10) -HourInterval 1 -TimeZone ([TimeZoneInfo]::Local.Id)
        }
        $link = @{ RunbookName = $runbook; ScheduleName = $s.Name; Parameters = @{ Days = 7 } }
        if ($s.RunOn) { $link.RunOn = $s.RunOn }
        $null = Register-AzAutomationScheduledRunbook @common @link
    }
}
if ($PSCmdlet.ShouldProcess($runbook, 'Start baseline jobs (sandbox and hybrid)')) {
    Start-AzAutomationRunbook @common -Name $runbook -Parameters @{ Days = 7 } | Select-Object JobId, Status
    Start-AzAutomationRunbook @common -Name $runbook -Parameters @{ Days = 7 } -RunOn $WorkerGroup | Select-Object JobId, Status
}
