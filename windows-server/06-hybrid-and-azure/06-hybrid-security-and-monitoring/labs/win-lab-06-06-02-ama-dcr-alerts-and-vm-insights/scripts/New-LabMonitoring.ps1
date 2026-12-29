#Requires -Modules Az.Accounts, Az.Monitor, Az.OperationalInsights, Az.ConnectedMachine, Az.Compute
<#
.SYNOPSIS
    win-lab-06-06-02 - Log Analytics workspace, DCR from dcr-windows-basic.json, AMA on an Arc server and an Azure VM,
    DCR associations and an e-mail action group. Run from an admin workstation after Connect-AzAccount.
.DESCRIPTION
    The DCR template contains the placeholder WORKSPACE_RESOURCE_ID, replaced at run time. Resources are tagged with
    lab=win-lab-06-06-02. Supports -WhatIf.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string] $ResourceGroup = 'rg-lab-06-06-02',
    [string] $Location = 'westeurope',
    [string] $ArcMachine = 'SRV01',
    [string] $ArcResourceGroup = 'rg-lab-arc',
    [string] $AzureVm = 'VM-AZ01',
    [Parameter(Mandatory)] [string] $AlertEmail
)
$ErrorActionPreference = 'Stop'
$tag = @{ lab = 'win-lab-06-06-02' }

if ($PSCmdlet.ShouldProcess($ResourceGroup, 'Workspace, DCR, AMA, associations, action group')) {
    New-AzResourceGroup -Name $ResourceGroup -Location $Location -Tag $tag -Force | Out-Null
    $law = New-AzOperationalInsightsWorkspace -ResourceGroupName $ResourceGroup -Name law-lab-06-06 -Location $Location -Sku PerGB2018 -RetentionInDays 30 -Tag $tag

    $json = (Get-Content (Join-Path $PSScriptRoot 'dcr-windows-basic.json') -Raw).Replace('WORKSPACE_RESOURCE_ID', $law.ResourceId).Replace('westeurope', $Location)
    $tmp = Join-Path $env:TEMP 'dcr-windows-basic.json'
    Set-Content -Path $tmp -Value $json
    $dcr = New-AzDataCollectionRule -Name dcr-windows-basic -ResourceGroupName $ResourceGroup -JsonFilePath $tmp

    $arc = Get-AzConnectedMachine -ResourceGroupName $ArcResourceGroup -Name $ArcMachine
    New-AzConnectedMachineExtension -ResourceGroupName $ArcResourceGroup -MachineName $ArcMachine -Location $arc.Location `
        -Name AzureMonitorWindowsAgent -Publisher Microsoft.Azure.Monitor -ExtensionType AzureMonitorWindowsAgent -EnableAutomaticUpgrade | Out-Null
    New-AzDataCollectionRuleAssociation -AssociationName "$ArcMachine-basic" -ResourceUri $arc.Id -DataCollectionRuleId $dcr.Id | Out-Null

    $vm = Get-AzVM -Name $AzureVm
    Set-AzVMExtension -ResourceGroupName $vm.ResourceGroupName -VMName $AzureVm -Location $vm.Location -Name AzureMonitorWindowsAgent `
        -Publisher Microsoft.Azure.Monitor -ExtensionType AzureMonitorWindowsAgent -TypeHandlerVersion 1.0 -EnableAutomaticUpgrade $true | Out-Null
    New-AzDataCollectionRuleAssociation -AssociationName "$AzureVm-basic" -ResourceUri $vm.Id -DataCollectionRuleId $dcr.Id | Out-Null

    $mail = New-AzActionGroupEmailReceiverObject -Name oncall -EmailAddress $AlertEmail
    New-AzActionGroup -ResourceGroupName $ResourceGroup -Name ag-lab-oncall -ShortName labOncall -Location Global -EmailReceiver $mail | Out-Null

    Get-AzDataCollectionRuleAssociation -ResourceUri $arc.Id | Select-Object Name, DataCollectionRuleId
}
