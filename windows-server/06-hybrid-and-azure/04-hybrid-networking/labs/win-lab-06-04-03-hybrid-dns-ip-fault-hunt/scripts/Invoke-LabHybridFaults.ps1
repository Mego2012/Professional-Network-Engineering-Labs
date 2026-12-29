#Requires -Version 7.2
#Requires -Modules Az.Accounts, Az.Compute, Az.Network, Az.DnsResolver
<#
.SYNOPSIS
    Injects seven hybrid DNS / addressing faults into the working baseline of lab 06-04-01 (resource group
    rg-lab-0604-03). Do not read before solving the lab.

.DESCRIPTION
    The baseline is lab 06-04-01's main.bicep + New-LabPrivateResolver.ps1 + Set-LabOnPremDns.ps1 deployed into
    -ResourceGroupName. Guest changes on vm-az01 are delayed by a one-time scheduled task so Run Command returns first.
    -Fault 1..7 or All.

.EXAMPLE
    .\Invoke-LabHybridFaults.ps1 -Fault All -WhatIf

.NOTES
    Lab: win-lab-06-04-03-hybrid-dns-ip-fault-hunt. Lab-owned resources only. Static review only - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$ResourceGroupName = 'rg-lab-0604-03',
    [ValidateSet('1', '2', '3', '4', '5', '6', '7', 'All')][string]$Fault = 'All'
)

$ErrorActionPreference = 'Stop'
$rg = $ResourceGroupName
$hub = Get-AzVirtualNetwork -ResourceGroupName $rg -Name vnet-hub
$loc = $hub.Location
function Test-Selected([string]$n) { $Fault -eq 'All' -or $Fault -eq $n }

if ((Test-Selected '1') -and $PSCmdlet.ShouldProcess('rs-hub', 'Fault 1')) {
    Remove-AzDnsForwardingRulesetVirtualNetworkLink -DnsForwardingRulesetName rs-hub -ResourceGroupName $rg -Name link-hub
}
if ((Test-Selected '2') -and $PSCmdlet.ShouldProcess('DC01', 'Fault 2')) {
    Invoke-AzVMRunCommand -ResourceGroupName $rg -VMName DC01 -CommandId RunPowerShellScript -ScriptString `
        'Set-DnsServerConditionalForwarderZone -Name azure.corp.example.com -MasterServers 10.20.252.5; Clear-DnsServerCache -Force' | Out-Null
}
if ((Test-Selected '3') -and $PSCmdlet.ShouldProcess('vnet-hub', 'Fault 3')) {
    $hub = Get-AzVirtualNetwork -ResourceGroupName $rg -Name vnet-hub
    $hub.DhcpOptions = New-Object Microsoft.Azure.Commands.Network.Models.PSDhcpOptions
    $hub.DhcpOptions.DnsServers = [System.Collections.Generic.List[string]]@('10.20.252.5')
    $hub | Set-AzVirtualNetwork | Out-Null
}
if ((Test-Selected '4') -and $PSCmdlet.ShouldProcess('vnet-app', 'Fault 4')) {
    $app = New-AzVirtualNetwork -ResourceGroupName $rg -Name vnet-app -Location $loc -AddressPrefix 10.0.200.0/24 -Tag @{ lab = 'win-lab-06-04-03' } `
        -Subnet (New-AzVirtualNetworkSubnetConfig -Name snet-app -AddressPrefix 10.0.200.0/24)
    Add-AzVirtualNetworkPeering -Name peer-hub-to-app -VirtualNetwork $hub -RemoteVirtualNetworkId $app.Id | Out-Null
    Add-AzVirtualNetworkPeering -Name peer-app-to-hub -VirtualNetwork $app -RemoteVirtualNetworkId $hub.Id | Out-Null
}
if ((Test-Selected '5') -and $PSCmdlet.ShouldProcess('vm-az01', 'Fault 5')) {
    $c = '$a = (Get-NetAdapter | Where-Object Status -eq Up | Select-Object -First 1).Name; ' +
    'Set-DnsClientServerAddress -InterfaceAlias $a -ServerAddresses 10.0.100.99'
    $at = (Get-Date).AddMinutes(2).ToString('HH:mm')
    $enc = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($c))
    Invoke-AzVMRunCommand -ResourceGroupName $rg -VMName vm-az01 -CommandId RunPowerShellScript -ScriptString `
        "schtasks /Create /TN LabNetFault5 /SC ONCE /ST $at /RU SYSTEM /RL HIGHEST /F /TR `"powershell.exe -NoProfile -EncodedCommand $enc`"" | Out-Null
}
if ((Test-Selected '6') -and $PSCmdlet.ShouldProcess('snet-dns-in', 'Fault 6')) {
    $nsg = New-AzNetworkSecurityGroup -ResourceGroupName $rg -Name nsg-snet-dns-in -Location $loc -Tag @{ lab = 'win-lab-06-04-03' }
    $nsg | Add-AzNetworkSecurityRuleConfig -Name Deny-OnPrem-All -Priority 100 -Direction Inbound -Access Deny -Protocol * `
        -SourceAddressPrefix 10.0.0.0/16 -SourcePortRange * -DestinationAddressPrefix * -DestinationPortRange * | Set-AzNetworkSecurityGroup | Out-Null
    $hub = Get-AzVirtualNetwork -ResourceGroupName $rg -Name vnet-hub
    $sn = Get-AzVirtualNetworkSubnetConfig -VirtualNetwork $hub -Name snet-dns-in
    $sn.NetworkSecurityGroup = $nsg
    $hub | Set-AzVirtualNetwork | Out-Null
}
if ((Test-Selected '7') -and $PSCmdlet.ShouldProcess('rule corp', 'Fault 7')) {
    $r = Get-AzDnsForwardingRulesetForwardingRule -ResourceGroupName $rg -DnsForwardingRulesetName rs-hub -Name corp
    Update-AzDnsForwardingRulesetForwardingRule -ResourceGroupName $rg -DnsForwardingRulesetName rs-hub -Name corp `
        -ForwardingRuleState Disabled -TargetDnsServer $r.TargetDnsServer | Out-Null
}
Write-Output "Fault injection '$Fault' submitted. Restart vm-az01 in 5 minutes so it picks up the VNet DNS change."
