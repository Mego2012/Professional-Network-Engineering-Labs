<#
.SYNOPSIS
    Read-only investigation report for an Automation account: recent jobs with exceptions and first error records,
    schedules and their links, assets, identity role assignments, runbook draft/published state and hybrid workers.

.DESCRIPTION
    Learner tool of lab win-lab-06-02-09-runbook-failure-investigation. Run on the admin PC. -Section selects the part:
      Jobs        jobs of the last -Hours hours: runbook, status, run on, start/end, exception, first Error record
      Schedules   schedules (enabled, next run) and their runbook links with parameters and RunOn
      Assets      variables (names, encrypted flag) and credentials (names only)
      Identity    role assignments of the account's system-assigned identity
      Runbooks    state (Published / Edit = has an unpublished draft), last modified
      Workers     hybrid worker groups and workers with last-seen time
    Nothing is changed.

.PARAMETER Section
    Jobs | Schedules | Assets | Identity | Runbooks | Workers.

.PARAMETER Hours
    Look-back window for jobs. Default 24.

.EXAMPLE
    .\Get-LabAutomationJobReport.ps1 -Section Jobs | Format-Table -AutoSize -Wrap

.NOTES
    Lab: win-lab-06-02-09-runbook-failure-investigation. Validation status: static review - not executed.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidateSet('Jobs', 'Schedules', 'Assets', 'Identity', 'Runbooks', 'Workers')]
    [string]$Section,

    [ValidateRange(1, 720)]
    [int]$Hours = 24,

    [ValidateNotNullOrEmpty()]
    [string]$ResourceGroupName = 'rg-lab-automation',

    [ValidateNotNullOrEmpty()]
    [string]$AccountName = 'aa-lab-ops'
)

$ErrorActionPreference = 'Stop'
$common = @{ ResourceGroupName = $ResourceGroupName; AutomationAccountName = $AccountName }

switch ($Section) {
    'Jobs' {
        Get-AzAutomationJob @common -StartTime (Get-Date).AddHours(-$Hours) | Sort-Object CreationTime -Descending | ForEach-Object {
            $j = Get-AzAutomationJob @common -Id $_.JobId
            $err = Get-AzAutomationJobOutput @common -Id $_.JobId -Stream Error -ErrorAction SilentlyContinue | Select-Object -First 1
            [pscustomobject]@{
                Runbook   = $j.RunbookName
                Status    = $j.Status
                RunOn     = if ($j.HybridWorker) { $j.HybridWorker } else { 'Azure' }
                Created   = $j.CreationTime.LocalDateTime.ToString('g')
                Ended     = if ($j.EndTime) { $j.EndTime.LocalDateTime.ToString('g') } else { '' }
                Params    = ($j.JobParameters.GetEnumerator() | ForEach-Object { "$($_.Key)=$($_.Value)" }) -join '; '
                Exception = $j.Exception
                FirstErr  = if ($err) { $err.Summary } else { '' }
            }
        }
    }
    'Schedules' {
        Get-AzAutomationSchedule @common | Select-Object Name, IsEnabled, Frequency, Interval, NextRun, TimeZone
        Get-AzAutomationScheduledRunbook @common | ForEach-Object {
            $d = Get-AzAutomationScheduledRunbook @common -JobScheduleId $_.JobScheduleId
            [pscustomobject]@{ Schedule = $d.ScheduleName; Runbook = $d.RunbookName; RunOn = $d.HybridWorker
                Parameters = ($d.Parameters.GetEnumerator() | ForEach-Object { "$($_.Key)=$($_.Value)" }) -join '; ' }
        }
    }
    'Assets' {
        Get-AzAutomationVariable @common | Select-Object Name, Encrypted, LastModifiedTime
        Get-AzAutomationCredential @common | Select-Object Name, UserName, LastModifiedTime
    }
    'Identity' {
        $aa = Get-AzAutomationAccount @common
        if (-not $aa.Identity.PrincipalId) { Write-Warning 'No system-assigned identity on the account.'; return }
        Get-AzRoleAssignment -ObjectId $aa.Identity.PrincipalId | Select-Object RoleDefinitionName, Scope
    }
    'Runbooks' {
        Get-AzAutomationRunbook @common | Select-Object Name, RunbookType, State, LogVerbose, LastModifiedTime
    }
    'Workers' {
        Get-AzAutomationHybridRunbookWorkerGroup @common | ForEach-Object {
            $g = $_.Name
            Get-AzAutomationHybridRunbookWorker @common -HybridRunbookWorkerGroupName $g |
                Select-Object @{ n = 'Group'; e = { $g } }, WorkerName, WorkerType, LastSeenDateTime
        }
    }
}
