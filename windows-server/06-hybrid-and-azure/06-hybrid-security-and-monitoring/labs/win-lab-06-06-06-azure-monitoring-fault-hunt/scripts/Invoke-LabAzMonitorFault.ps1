#Requires -Modules Az.Accounts, Az.Monitor, Az.ConnectedMachine, Az.OperationalInsights
<#
.SYNOPSIS
    ANSWER KEY - injects the six Azure Monitor faults of win-lab-06-06-06. Run from the partner's workstation after
    Connect-AzAccount. Faults that are quicker in the portal are printed as instructions.
.DESCRIPTION
    F1 Remove the dcr-windows-basic association from SRV01
    F2 (portal) Edit dcr-windows-basic: change 'Application!...' to 'Applications!...' (channel that does not exist)
    F3 Create law-lab-other and point the DCR's destination to it (portal: DCR > Data sources > Destination)
    F4 (portal) Heartbeat alert query: 'where LastSeen < ago(10m)' -> 'where LastSeen < ago(24h)'
    F5 (portal) Remove the e-mail receiver from ag-lab-oncall
    F6 Remove the MSVMI-* (VM insights) DCR association from SRV01
    Supports -WhatIf.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)] [ValidateSet('F1', 'F2', 'F3', 'F4', 'F5', 'F6')] [string[]] $Fault,
    [string] $ResourceGroup = 'rg-lab-06-06-02',
    [string] $ArcResourceGroup = 'rg-lab-arc',
    [string] $ArcMachine = 'SRV01'
)
$ErrorActionPreference = 'Stop'
$arc = Get-AzConnectedMachine -ResourceGroupName $ArcResourceGroup -Name $ArcMachine

foreach ($f in $Fault) {
    if (-not $PSCmdlet.ShouldProcess($f, 'Inject')) { continue }
    switch ($f) {
        'F1' {
            Get-AzDataCollectionRuleAssociation -ResourceUri $arc.Id | Where-Object DataCollectionRuleId -like '*dcr-windows-basic' |
                ForEach-Object { Remove-AzDataCollectionRuleAssociation -AssociationName $_.Name -ResourceUri $arc.Id }
        }
        'F2' { Write-Output "F2 (portal): dcr-windows-basic > Data sources > Windows Event Logs > Custom: change 'Application!' to 'Applications!'" }
        'F3' {
            $loc = (Get-AzResourceGroup $ResourceGroup).Location
            New-AzOperationalInsightsWorkspace -ResourceGroupName $ResourceGroup -Name law-lab-other -Location $loc -Sku PerGB2018 -RetentionInDays 30 | Out-Null
            Write-Output 'F3 (portal): dcr-windows-basic > Data sources > each source > Destination: replace law-lab-06-06 with law-lab-other'
        }
        'F4' { Write-Output "F4 (portal): heartbeat alert rule > Condition > query: replace ago(10m) with ago(24h)" }
        'F5' { Write-Output 'F5 (portal): ag-lab-oncall > Notifications: delete the e-mail receiver (keep the action group)' }
        'F6' {
            Get-AzDataCollectionRuleAssociation -ResourceUri $arc.Id | Where-Object DataCollectionRuleId -like '*MSVMI-*' |
                ForEach-Object { Remove-AzDataCollectionRuleAssociation -AssociationName $_.Name -ResourceUri $arc.Id }
        }
    }
    Write-Output "Injected $f"
}
