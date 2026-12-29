<#
.SYNOPSIS
    Runbook: nightly governance report - resources without the required tag and the number of write operations in
    the activity log of the last N days.

.DESCRIPTION
    Runbook body for lab win-lab-06-02-09-runbook-failure-investigation (imported as Get-LabNightlyReport).
    Authenticates with the Automation account's system-assigned managed identity (needs Reader on the resource group).
    The tag name comes from the Automation variable asset 'ReportTagName'. Works in the sandbox and on a hybrid worker
    (Az modules must exist on the worker for the hybrid run - see the lab README).

.PARAMETER Days
    Look-back window for the activity log (1-30).

.PARAMETER ResourceGroupName
    Resource group to report on. Default rg-lab-automation.

.NOTES
    Lab: win-lab-06-02-09-runbook-failure-investigation. Validation status: static review - not executed.
#>
param(
    [ValidateRange(1, 30)]
    [int]$Days = 7,
    [string]$ResourceGroupName = 'rg-lab-automation'
)

$ErrorActionPreference = 'Stop'
$null = Disable-AzContextAutosave -Scope Process
$null = Connect-AzAccount -Identity
$tagName = Get-AutomationVariable -Name 'ReportTagName'
Write-Verbose "Tag '$tagName', window $Days days, worker '$env:COMPUTERNAME'."

$missing = Get-AzResource -ResourceGroupName $ResourceGroupName |
    Where-Object { -not $_.Tags -or -not $_.Tags.ContainsKey($tagName) } |
    Select-Object Name, ResourceType
$writes = Get-AzActivityLog -ResourceGroupName $ResourceGroupName -StartTime (Get-Date).AddDays(-$Days) -WarningAction SilentlyContinue |
    Where-Object { $_.Authorization.Action -like '*/write' }

[pscustomobject]@{
    ResourceGroup   = $ResourceGroupName
    MissingTag      = $tagName
    MissingCount    = @($missing).Count
    WriteOperations = @($writes).Count
    RanOn           = $env:COMPUTERNAME
    GeneratedUtc    = (Get-Date).ToUniversalTime().ToString('s')
}
$missing
