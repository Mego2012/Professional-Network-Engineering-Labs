<#
.SYNOPSIS
    Runbook: reports resources in a resource group that do not carry a required tag.

.DESCRIPTION
    Runbook body for lab win-lab-06-02-03-first-automation-runbook (imported as runbook Get-LabTagReport).
    Authenticates with the Automation account's system-assigned managed identity - no credential, certificate or
    Run As account. Writes one object per non-compliant resource to the Output stream, a summary to Verbose and a
    Warning when nothing was found (to show the streams in the job view).

.PARAMETER ResourceGroupName
    Resource group to inspect. Default rg-lab-automation.

.PARAMETER TagName
    Required tag. Default Owner.

.NOTES
    Lab: win-lab-06-02-03-first-automation-runbook. Validation status: static review - not executed.
#>
param(
    [string]$ResourceGroupName = 'rg-lab-automation',
    [string]$TagName = 'Owner'
)

$ErrorActionPreference = 'Stop'
$VerbosePreference = 'Continue'   # the job shows Verbose only if verbose logging is enabled on the runbook

# Never let the job inherit a context from another job in the same sandbox
$null = Disable-AzContextAutosave -Scope Process
$null = Connect-AzAccount -Identity
Write-Verbose "Connected as managed identity; checking '$ResourceGroupName' for tag '$TagName'."

$resources = Get-AzResource -ResourceGroupName $ResourceGroupName
$missing = $resources | Where-Object { -not $_.Tags -or -not $_.Tags.ContainsKey($TagName) }

foreach ($r in $missing) {
    [pscustomobject]@{ Name = $r.Name; Type = $r.ResourceType; MissingTag = $TagName }
}
if (-not $missing) { Write-Warning "All $($resources.Count) resources carry the tag '$TagName'." }
Write-Verbose "Checked $($resources.Count) resources, $(@($missing).Count) without '$TagName'."
