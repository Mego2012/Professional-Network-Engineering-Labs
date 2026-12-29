#Requires -Version 7.2
#Requires -Modules Az.Accounts, Az.Resources
<#
.SYNOPSIS
    Creates the tagged lab resource group and deploys main.bicep (one Windows Server VM, no public IP).

.DESCRIPTION
    - Prompts for the VM's local administrator password with Read-Host -AsSecureString (never stored).
    - Creates resource group <ResourceGroupName> with tags lab=<LabTag> and purpose=az-802-training.
    - Runs New-AzResourceGroupDeployment with main.bicep from the same folder (Bicep CLI must be on PATH).
    Run Connect-AzAccount and Set-AzContext first.

.EXAMPLE
    .\Deploy-LabVm.ps1 -ResourceGroupName rg-lab-0603-01 -Location westeurope -WhatIf

.NOTES
    Lab: win-lab-06-03-01-azure-vm-disks-network-basics. Static review only - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$ResourceGroupName = 'rg-lab-0603-01',
    [Parameter(Mandatory)][string]$Location,
    [string]$VmSize = 'Standard_B2s_v2',
    [string]$LabTag = 'win-lab-06-03-01'
)

$ErrorActionPreference = 'Stop'
$template = Join-Path $PSScriptRoot 'main.bicep'
if (-not (Get-AzContext)) { throw 'Run Connect-AzAccount first.' }

if ($PSCmdlet.ShouldProcess($ResourceGroupName, "Create resource group in $Location")) {
    New-AzResourceGroup -Name $ResourceGroupName -Location $Location -Tag @{ lab = $LabTag; purpose = 'az-802-training' } -Force | Out-Null
}

$adminPassword = Read-Host -AsSecureString -Prompt 'Local administrator password for vm-ws01 (12+ chars, complex)'

if ($PSCmdlet.ShouldProcess($ResourceGroupName, "Deploy $template")) {
    $result = New-AzResourceGroupDeployment -ResourceGroupName $ResourceGroupName -Name 'lab-0603-01' `
        -TemplateFile $template -adminPassword $adminPassword -vmSize $VmSize -labTag $LabTag
    $result.Outputs | Format-Table -AutoSize
}
