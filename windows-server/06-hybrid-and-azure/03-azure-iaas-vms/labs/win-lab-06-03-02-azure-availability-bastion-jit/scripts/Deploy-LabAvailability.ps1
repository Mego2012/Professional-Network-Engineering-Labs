#Requires -Version 7.2
#Requires -Modules Az.Accounts, Az.Resources, Az.Compute
<#
.SYNOPSIS
    Checks zone support for the VM size, creates the tagged resource group and deploys main.bicep.

.DESCRIPTION
    - Lists the zones in which -VmSize is offered in -Location (Get-AzComputeResourceSku) and stops if -Zone is not one of them.
    - Prompts for the local administrator password with Read-Host -AsSecureString.
    - Deploys two availability-set VMs, one zonal VM with a public IP and NIC NSG, and Bastion Developer.

.EXAMPLE
    .\Deploy-LabAvailability.ps1 -Location westeurope -Zone 1 -WhatIf

.NOTES
    Lab: win-lab-06-03-02-azure-availability-bastion-jit. Static review only - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$ResourceGroupName = 'rg-lab-0603-02',
    [Parameter(Mandatory)][string]$Location,
    [ValidateSet('1', '2', '3')][string]$Zone = '1',
    [string]$VmSize = 'Standard_B2s_v2'
)

$ErrorActionPreference = 'Stop'
$sku = Get-AzComputeResourceSku -Location $Location |
    Where-Object { $_.ResourceType -eq 'virtualMachines' -and $_.Name -eq $VmSize }
if (-not $sku) { throw "$VmSize is not offered in $Location." }
$zones = $sku.LocationInfo.Zones
Write-Output ("{0} zones in {1}: {2}" -f $VmSize, $Location, ($zones -join ', '))
if ($sku.Restrictions | Where-Object ReasonCode -eq 'NotAvailableForSubscription') {
    Write-Warning "$VmSize has restrictions for this subscription: $($sku.Restrictions.RestrictionInfo.Zones -join ', ')"
}
if ($Zone -notin $zones) { throw "Zone $Zone does not offer $VmSize; choose one of: $($zones -join ', ')" }

if ($PSCmdlet.ShouldProcess($ResourceGroupName, "Create resource group in $Location")) {
    New-AzResourceGroup -Name $ResourceGroupName -Location $Location -Tag @{ lab = 'win-lab-06-03-02'; purpose = 'az-802-training' } -Force | Out-Null
}
$adminPassword = Read-Host -AsSecureString -Prompt 'Local administrator password for the lab VMs'
if ($PSCmdlet.ShouldProcess($ResourceGroupName, 'Deploy availability set, zonal VM and Bastion Developer')) {
    New-AzResourceGroupDeployment -ResourceGroupName $ResourceGroupName -Name 'lab-0603-02' `
        -TemplateFile (Join-Path $PSScriptRoot 'main.bicep') -adminPassword $adminPassword -zone $Zone -vmSize $VmSize |
        Select-Object ProvisioningState, Outputs
}
