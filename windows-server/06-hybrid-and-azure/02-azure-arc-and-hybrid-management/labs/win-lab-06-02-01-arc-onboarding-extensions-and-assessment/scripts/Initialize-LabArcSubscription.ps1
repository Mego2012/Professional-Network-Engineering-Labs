<#
.SYNOPSIS
    Prepares the learner subscription for Azure Arc: resource providers and a tagged resource group.

.DESCRIPTION
    Task 1 of lab win-lab-06-02-01-arc-onboarding-extensions-and-assessment. Run on the admin PC (PowerShell 7 + Az) or
    in Azure Cloud Shell after Connect-AzAccount. Registers Microsoft.HybridCompute, Microsoft.GuestConfiguration,
    Microsoft.HybridConnectivity and Microsoft.Maintenance, creates rg-lab-arc with Lab/Owner/Expires tags and prints
    the values the onboarding script on the server needs.

.PARAMETER ResourceGroupName
    Default rg-lab-arc.

.PARAMETER Location
    Azure region. Default westeurope.

.EXAMPLE
    .\Initialize-LabArcSubscription.ps1 -WhatIf

.NOTES
    Lab: win-lab-06-02-01-arc-onboarding-extensions-and-assessment. Validation status: static review - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateNotNullOrEmpty()]
    [string]$ResourceGroupName = 'rg-lab-arc',

    [ValidateNotNullOrEmpty()]
    [string]$Location = 'westeurope'
)

$ErrorActionPreference = 'Stop'
$ctx = Get-AzContext
if (-not $ctx) { throw 'Run Connect-AzAccount first.' }

foreach ($ns in 'Microsoft.HybridCompute', 'Microsoft.GuestConfiguration', 'Microsoft.HybridConnectivity', 'Microsoft.Maintenance') {
    $state = (Get-AzResourceProvider -ProviderNamespace $ns).RegistrationState | Select-Object -First 1
    if ($state -ne 'Registered' -and $PSCmdlet.ShouldProcess($ns, 'Register resource provider')) {
        $null = Register-AzResourceProvider -ProviderNamespace $ns
    }
}

$tags = @{ Lab = 'win-lab-06-02-01'; Owner = $ctx.Account.Id; Expires = (Get-Date).AddDays(2).ToString('yyyy-MM-dd') }
if ($PSCmdlet.ShouldProcess($ResourceGroupName, "Create resource group in $Location")) {
    $null = New-AzResourceGroup -Name $ResourceGroupName -Location $Location -Tag $tags -Force
}

[pscustomobject]@{
    TenantId       = $ctx.Tenant.Id
    SubscriptionId = $ctx.Subscription.Id
    ResourceGroup  = $ResourceGroupName
    Location       = $Location
    Providers      = (Get-AzResourceProvider -ProviderNamespace Microsoft.HybridCompute).RegistrationState | Select-Object -First 1
}
