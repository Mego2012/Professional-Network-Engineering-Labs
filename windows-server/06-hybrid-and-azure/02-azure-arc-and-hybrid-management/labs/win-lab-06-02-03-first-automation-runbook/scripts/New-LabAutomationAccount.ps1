<#
.SYNOPSIS
    Creates the lab Automation account with a system-assigned managed identity and least-privilege access.

.DESCRIPTION
    Task 1 of lab win-lab-06-02-03-first-automation-runbook. Run on the admin PC or in Cloud Shell after Connect-AzAccount.
    Creates rg-lab-automation (tagged), Automation account aa-lab-ops (Basic) with a system-assigned identity, assigns
    the identity the Reader role on the resource group only, and creates two sample resources (a tagged and an
    untagged empty network security group - free) for the runbook to report on.

.PARAMETER ResourceGroupName
    Default rg-lab-automation.

.PARAMETER AccountName
    Default aa-lab-ops.

.PARAMETER Location
    Default westeurope.

.EXAMPLE
    .\New-LabAutomationAccount.ps1 -WhatIf

.NOTES
    Lab: win-lab-06-02-03-first-automation-runbook. Validation status: static review - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateNotNullOrEmpty()]
    [string]$ResourceGroupName = 'rg-lab-automation',

    [ValidateNotNullOrEmpty()]
    [string]$AccountName = 'aa-lab-ops',

    [ValidateNotNullOrEmpty()]
    [string]$Location = 'westeurope'
)

$ErrorActionPreference = 'Stop'
$ctx = Get-AzContext
if (-not $ctx) { throw 'Run Connect-AzAccount first.' }
$tags = @{ Lab = 'win-lab-06-02-03'; Owner = $ctx.Account.Id; Expires = (Get-Date).AddDays(2).ToString('yyyy-MM-dd') }

if ($PSCmdlet.ShouldProcess($ResourceGroupName, 'Create resource group')) {
    $rg = New-AzResourceGroup -Name $ResourceGroupName -Location $Location -Tag $tags -Force
}
if ($PSCmdlet.ShouldProcess($AccountName, 'Create Automation account with system-assigned identity')) {
    $aa = Get-AzAutomationAccount -ResourceGroupName $ResourceGroupName -Name $AccountName -ErrorAction SilentlyContinue
    if (-not $aa) {
        $aa = New-AzAutomationAccount -ResourceGroupName $ResourceGroupName -Name $AccountName -Location $Location `
            -Plan Basic -AssignSystemIdentity -Tags $tags
    }
    # Role assignment can fail for a few seconds until the identity has replicated - retry briefly.
    for ($i = 1; $i -le 6; $i++) {
        try {
            if (-not (Get-AzRoleAssignment -ObjectId $aa.Identity.PrincipalId -Scope $rg.ResourceId -RoleDefinitionName Reader -ErrorAction SilentlyContinue)) {
                $null = New-AzRoleAssignment -ObjectId $aa.Identity.PrincipalId -RoleDefinitionName Reader -Scope $rg.ResourceId
            }
            break
        } catch { Start-Sleep -Seconds 10 }
    }
}
if ($PSCmdlet.ShouldProcess('nsg-tagged, nsg-untagged', 'Create sample resources')) {
    $null = New-AzNetworkSecurityGroup -ResourceGroupName $ResourceGroupName -Location $Location -Name nsg-tagged -Tag @{ Owner = 'netops' } -Force
    $null = New-AzNetworkSecurityGroup -ResourceGroupName $ResourceGroupName -Location $Location -Name nsg-untagged -Force
}

Get-AzAutomationAccount -ResourceGroupName $ResourceGroupName -Name $AccountName |
    Select-Object AutomationAccountName, Location, Plan, @{ n = 'IdentityPrincipalId'; e = { $_.Identity.PrincipalId } }
