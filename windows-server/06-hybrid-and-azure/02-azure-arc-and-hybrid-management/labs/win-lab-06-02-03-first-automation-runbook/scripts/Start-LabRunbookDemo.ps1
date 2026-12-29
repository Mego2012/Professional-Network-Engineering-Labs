<#
.SYNOPSIS
    Imports, publishes, starts and schedules the lab runbook and prints the job streams.

.DESCRIPTION
    Tasks 3-5 of lab win-lab-06-02-03-first-automation-runbook. Run on the admin PC or in Cloud Shell.
      -Step Import    imports Get-LabTagReport.runbook.ps1 as a PowerShell runbook (draft) with verbose logging on
      -Step Publish   publishes the draft
      -Step Run       starts the published runbook with parameters, waits for completion and shows all streams
      -Step Schedule  creates a daily schedule 15 minutes from now and links the runbook with parameters

.PARAMETER Step
    Import | Publish | Run | Schedule.

.PARAMETER TagName
    Parameter passed to the runbook. Default Owner.

.EXAMPLE
    .\Start-LabRunbookDemo.ps1 -Step Run -TagName CostCenter

.NOTES
    Lab: win-lab-06-02-03-first-automation-runbook. Validation status: static review - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateSet('Import', 'Publish', 'Run', 'Schedule')]
    [string]$Step,

    [ValidateNotNullOrEmpty()]
    [string]$TagName = 'Owner',

    [ValidateNotNullOrEmpty()]
    [string]$ResourceGroupName = 'rg-lab-automation',

    [ValidateNotNullOrEmpty()]
    [string]$AccountName = 'aa-lab-ops'
)

$ErrorActionPreference = 'Stop'
$common = @{ ResourceGroupName = $ResourceGroupName; AutomationAccountName = $AccountName }
$runbook = 'Get-LabTagReport'
$params = @{ ResourceGroupName = $ResourceGroupName; TagName = $TagName }

switch ($Step) {
    'Import' {
        $path = Join-Path $PSScriptRoot 'Get-LabTagReport.runbook.ps1'
        # Import requires the file name to match the runbook name, so copy to a temporary file first
        $tmp = Join-Path ([IO.Path]::GetTempPath()) "$runbook.ps1"
        Copy-Item $path $tmp -Force
        if ($PSCmdlet.ShouldProcess($runbook, 'Import as PowerShell runbook (draft)')) {
            Import-AzAutomationRunbook @common -Path $tmp -Name $runbook -Type PowerShell -LogVerbose $true -Force |
                Select-Object Name, State, RunbookType
        }
    }
    'Publish' {
        if ($PSCmdlet.ShouldProcess($runbook, 'Publish')) { Publish-AzAutomationRunbook @common -Name $runbook | Select-Object Name, State }
    }
    'Run' {
        if ($PSCmdlet.ShouldProcess($runbook, "Start with TagName=$TagName")) {
            $job = Start-AzAutomationRunbook @common -Name $runbook -Parameters $params
            do { Start-Sleep -Seconds 10; $job = Get-AzAutomationJob @common -Id $job.JobId } while ($job.Status -in 'New', 'Activating', 'Queued', 'Starting', 'Running', 'Resuming')
            $job | Select-Object JobId, Status, StartTime, EndTime, Exception
            Get-AzAutomationJobOutput @common -Id $job.JobId -Stream Any |
                ForEach-Object { $r = $_ | Get-AzAutomationJobOutputRecord; [pscustomobject]@{ Stream = $_.Type; Value = ($r.Value | Out-String).Trim() } }
        }
    }
    'Schedule' {
        $name = 'daily-tag-report'
        if ($PSCmdlet.ShouldProcess($name, 'Create daily schedule and link runbook')) {
            $null = New-AzAutomationSchedule @common -Name $name -StartTime (Get-Date).AddMinutes(15) -DayInterval 1 -TimeZone ([TimeZoneInfo]::Local.Id)
            Register-AzAutomationScheduledRunbook @common -RunbookName $runbook -ScheduleName $name -Parameters $params |
                Select-Object RunbookName, ScheduleName
        }
    }
}
