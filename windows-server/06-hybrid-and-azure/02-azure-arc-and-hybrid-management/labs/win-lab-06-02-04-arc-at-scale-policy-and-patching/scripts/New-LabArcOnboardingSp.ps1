<#
.SYNOPSIS
    Creates the resource group and a short-lived onboarding service principal scoped to it.

.DESCRIPTION
    Task 1 of lab win-lab-06-02-04-arc-at-scale-policy-and-patching. Run on the admin PC after Connect-AzAccount.
    Creates rg-lab-arc-scale (tagged) and service principal sp-lab-arc-onboard with ONLY the role
    'Azure Connected Machine Onboarding' on that resource group and a secret that expires after -SecretDays days.
    The secret is displayed once so you can type it into Get-Credential on the servers; it is not written to disk.

.PARAMETER ResourceGroupName
    Default rg-lab-arc-scale.

.PARAMETER Location
    Default westeurope.

.PARAMETER SecretDays
    Secret lifetime in days. Default 1.

.EXAMPLE
    .\New-LabArcOnboardingSp.ps1 -WhatIf

.NOTES
    Lab: win-lab-06-02-04-arc-at-scale-policy-and-patching. Validation status: static review - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateNotNullOrEmpty()]
    [string]$ResourceGroupName = 'rg-lab-arc-scale',

    [ValidateNotNullOrEmpty()]
    [string]$Location = 'westeurope',

    [ValidateRange(1, 7)]
    [int]$SecretDays = 1
)

$ErrorActionPreference = 'Stop'
$ctx = Get-AzContext
if (-not $ctx) { throw 'Run Connect-AzAccount first.' }
$tags = @{ Lab = 'win-lab-06-02-04'; Owner = $ctx.Account.Id; Expires = (Get-Date).AddDays(2).ToString('yyyy-MM-dd') }

if ($PSCmdlet.ShouldProcess($ResourceGroupName, 'Create resource group')) {
    $rg = New-AzResourceGroup -Name $ResourceGroupName -Location $Location -Tag $tags -Force
}
if ($PSCmdlet.ShouldProcess('sp-lab-arc-onboard', "Create SP with 'Azure Connected Machine Onboarding' on $ResourceGroupName")) {
    $sp = New-AzADServicePrincipal -DisplayName 'sp-lab-arc-onboard' -EndDate (Get-Date).AddDays($SecretDays)
    for ($i = 1; $i -le 6; $i++) {
        try {
            $null = New-AzRoleAssignment -ApplicationId $sp.AppId -RoleDefinitionName 'Azure Connected Machine Onboarding' -Scope $rg.ResourceId
            break
        } catch { Start-Sleep -Seconds 10 }
    }
    Write-Warning 'The secret below is shown once. Type it into Get-Credential on each server; do not save it in a file or script.'
    [pscustomobject]@{
        TenantId       = $ctx.Tenant.Id
        SubscriptionId = $ctx.Subscription.Id
        AppId          = $sp.AppId
        Secret         = $sp.PasswordCredentials.SecretText
        Expires        = $sp.PasswordCredentials.EndDateTime
    } | Format-List
}
