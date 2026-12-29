<#
.SYNOPSIS
    Imports and publishes the worker runbook, starts it on hwg-lab and creates an expiring webhook.

.DESCRIPTION
    Tasks 3-4 of lab win-lab-06-02-06-hybrid-runbook-worker-operations. Run on the admin PC.
      -Step Publish   import Restart-LabServiceOnWorker (PowerShell), publish
      -Step Run       start with -RunOn hwg-lab and print the job result and output
      -Step Webhook   create webhook wh-restart-service (expires in -WebhookDays days, runs on hwg-lab). The URI is
                      shown ONCE: store it in a secret store (e.g. Key Vault) - it cannot be retrieved later.

.PARAMETER Step
    Publish | Run | Webhook.

.PARAMETER RunOn
    Hybrid worker group name. Use '' to run in the Azure sandbox (used to demonstrate a fault).

.EXAMPLE
    .\Publish-LabWorkerRunbook.ps1 -Step Run -ServiceName W32Time

.NOTES
    Lab: win-lab-06-02-06-hybrid-runbook-worker-operations. Validation status: static review - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateSet('Publish', 'Run', 'Webhook')]
    [string]$Step,

    [string]$RunOn = 'hwg-lab',

    [ValidateNotNullOrEmpty()]
    [string]$ServiceName = 'Spooler',

    [ValidateRange(1, 30)]
    [int]$WebhookDays = 7,

    [ValidateNotNullOrEmpty()]
    [string]$ResourceGroupName = 'rg-lab-automation',

    [ValidateNotNullOrEmpty()]
    [string]$AccountName = 'aa-lab-ops'
)

$ErrorActionPreference = 'Stop'
$common = @{ ResourceGroupName = $ResourceGroupName; AutomationAccountName = $AccountName }
$runbook = 'Restart-LabServiceOnWorker'

switch ($Step) {
    'Publish' {
        $tmp = Join-Path ([IO.Path]::GetTempPath()) "$runbook.ps1"
        Copy-Item (Join-Path $PSScriptRoot "$runbook.runbook.ps1") $tmp -Force
        if ($PSCmdlet.ShouldProcess($runbook, 'Import and publish')) {
            $null = Import-AzAutomationRunbook @common -Path $tmp -Name $runbook -Type PowerShell -LogVerbose $true -Force
            Publish-AzAutomationRunbook @common -Name $runbook | Select-Object Name, State
        }
    }
    'Run' {
        $start = @{ Name = $runbook; Parameters = @{ ServiceName = $ServiceName } }
        if ($RunOn) { $start.RunOn = $RunOn }
        if ($PSCmdlet.ShouldProcess($runbook, "Start on '$(if ($RunOn) { $RunOn } else { 'Azure sandbox' })'")) {
            $job = Start-AzAutomationRunbook @common @start
            $deadline = (Get-Date).AddMinutes(10)   # a job queued to an offline worker never starts - stop waiting
            do { Start-Sleep -Seconds 10; $job = Get-AzAutomationJob @common -Id $job.JobId } while ($job.Status -in 'New', 'Activating', 'Queued', 'Starting', 'Running' -and (Get-Date) -lt $deadline)
            $job | Select-Object JobId, Status, HybridWorker, StartTime, EndTime, Exception
            Get-AzAutomationJobOutput @common -Id $job.JobId -Stream Any | Select-Object Type, Summary
        }
    }
    'Webhook' {
        if ($PSCmdlet.ShouldProcess('wh-restart-service', "Create webhook expiring in $WebhookDays days")) {
            $whArgs = @{ Name = 'wh-restart-service'; RunbookName = $runbook; IsEnabled = $true; ExpiryTime = (Get-Date).AddDays($WebhookDays); Force = $true }
            if ($RunOn) { $whArgs.RunOn = $RunOn }
            $wh = New-AzAutomationWebhook @common @whArgs
            Write-Warning 'Copy the WebhookURI now into a secret store; it is never shown again. Anyone with the URI can start the runbook.'
            $wh | Select-Object Name, IsEnabled, ExpiryTime, RunOn, WebhookURI
        }
    }
}
