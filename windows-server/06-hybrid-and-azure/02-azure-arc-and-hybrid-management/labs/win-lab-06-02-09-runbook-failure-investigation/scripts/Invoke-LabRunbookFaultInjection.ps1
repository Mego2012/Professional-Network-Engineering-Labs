<#
.SYNOPSIS
    Injects the Automation faults of the runbook failure investigation. FOR THE PARTNER / INSTRUCTOR.

.DESCRIPTION
    Lab win-lab-06-02-09-runbook-failure-investigation. Run on the admin PC. Faults:
      F1  Reader role of the account's managed identity on the resource group removed
      F2  variable asset ReportTagName deleted
      F3  version 2 published with a misspelled cmdlet, then the corrected text saved as DRAFT only
      F4  (paper fault) - nothing to inject; the README gives a job history to analyse
      F5  schedule report-cloud disabled
      F6  (manual) pause or shut down SRV-ARC01 so the hybrid worker stops pulling jobs
      F7  schedule report-hybrid re-linked with the parameter Days = 'all' (wrong type for [int])
    Undo by re-running New-LabRunbookFaultBaseline.ps1 plus the role and schedule commands in the README cleanup.

.PARAMETER Fault
    Any of F1, F2, F3, F5, F7.

.EXAMPLE
    .\Invoke-LabRunbookFaultInjection.ps1 -Fault F1, F2, F3, F5, F7 -WhatIf

.NOTES
    Lab: win-lab-06-02-09-runbook-failure-investigation. Validation status: static review - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateSet('F1', 'F2', 'F3', 'F5', 'F7')]
    [string[]]$Fault,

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
$source = Join-Path $PSScriptRoot "$runbook.runbook.ps1"
$tmp = Join-Path ([IO.Path]::GetTempPath()) "$runbook.ps1"

foreach ($f in $Fault) {
    if (-not $PSCmdlet.ShouldProcess($f, 'Inject')) { continue }
    switch ($f) {
        'F1' {
            $aa = Get-AzAutomationAccount @common
            $rg = Get-AzResourceGroup -Name $ResourceGroupName
            Remove-AzRoleAssignment -ObjectId $aa.Identity.PrincipalId -RoleDefinitionName Reader -Scope $rg.ResourceId
        }
        'F2' { Remove-AzAutomationVariable @common -Name ReportTagName }
        'F3' {
            (Get-Content $source -Raw).Replace('Get-AzResource -ResourceGroupName', 'Get-AzResoruce -ResourceGroupName') | Set-Content $tmp
            $null = Import-AzAutomationRunbook @common -Path $tmp -Name $runbook -Type PowerShell -LogVerbose $true -Force
            $null = Publish-AzAutomationRunbook @common -Name $runbook
            Copy-Item $source $tmp -Force
            $null = Import-AzAutomationRunbook @common -Path $tmp -Name $runbook -Type PowerShell -LogVerbose $true -Force   # draft only
        }
        'F5' { $null = Set-AzAutomationSchedule @common -Name report-cloud -IsEnabled $false }
        'F7' {
            Unregister-AzAutomationScheduledRunbook @common -RunbookName $runbook -ScheduleName report-hybrid -Force
            $null = Register-AzAutomationScheduledRunbook @common -RunbookName $runbook -ScheduleName report-hybrid -RunOn $WorkerGroup -Parameters @{ Days = 'all' }
        }
    }
    Write-Output "$f injected."
}
