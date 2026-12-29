#Requires -Version 7.2
#Requires -Modules Az.Accounts, Az.Network, Az.DnsResolver
<#
.SYNOPSIS
    Builds the Azure DNS Private Resolver for vnet-hub: inbound endpoint 10.20.252.4, outbound endpoint,
    forwarding ruleset rs-hub with rule corp.example.com. -> DC01, linked to vnet-hub.

.DESCRIPTION
    Uses the delegated subnets snet-dns-in and snet-dns-out created by main.bicep. Each step is skipped if the
    object exists, so the script can be re-run after a partial failure.

.EXAMPLE
    .\New-LabPrivateResolver.ps1 -ResourceGroupName rg-lab-0604-01 -WhatIf

.NOTES
    Lab: win-lab-06-04-01-hybrid-dns-private-resolver-basics. Static review only - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$ResourceGroupName = 'rg-lab-0604-01',
    [string]$VNetName = 'vnet-hub',
    [ipaddress]$InboundIP = '10.20.252.4',
    [ipaddress[]]$OnPremDns = @('10.0.100.10'),
    [string]$OnPremDomain = 'corp.example.com.'
)

$ErrorActionPreference = 'Stop'
$rg = $ResourceGroupName
$vnet = Get-AzVirtualNetwork -ResourceGroupName $rg -Name $VNetName
$loc = $vnet.Location
$snIn = Get-AzVirtualNetworkSubnetConfig -VirtualNetwork $vnet -Name snet-dns-in
$snOut = Get-AzVirtualNetworkSubnetConfig -VirtualNetwork $vnet -Name snet-dns-out
$tags = @{ lab = 'win-lab-06-04-01' }

if (-not (Get-AzDnsResolver -ResourceGroupName $rg -Name dnspr-hub -ErrorAction SilentlyContinue) -and
    $PSCmdlet.ShouldProcess('dnspr-hub', 'Create DNS Private Resolver')) {
    New-AzDnsResolver -Name dnspr-hub -ResourceGroupName $rg -Location $loc -VirtualNetworkId $vnet.Id -Tag $tags | Out-Null
}
if (-not (Get-AzDnsResolverInboundEndpoint -DnsResolverName dnspr-hub -ResourceGroupName $rg -Name in-hub -ErrorAction SilentlyContinue) -and
    $PSCmdlet.ShouldProcess('in-hub', "Inbound endpoint $InboundIP")) {
    $ipc = New-AzDnsResolverIPConfigurationObject -PrivateIPAllocationMethod Static -PrivateIPAddress $InboundIP.IPAddressToString -SubnetId $snIn.Id
    New-AzDnsResolverInboundEndpoint -DnsResolverName dnspr-hub -Name in-hub -ResourceGroupName $rg -Location $loc -IpConfiguration $ipc -Tag $tags | Out-Null
}
$out = Get-AzDnsResolverOutboundEndpoint -DnsResolverName dnspr-hub -ResourceGroupName $rg -Name out-hub -ErrorAction SilentlyContinue
if (-not $out -and $PSCmdlet.ShouldProcess('out-hub', 'Outbound endpoint')) {
    $out = New-AzDnsResolverOutboundEndpoint -DnsResolverName dnspr-hub -Name out-hub -ResourceGroupName $rg -Location $loc -SubnetId $snOut.Id -Tag $tags
}
$rs = Get-AzDnsForwardingRuleset -ResourceGroupName $rg -Name rs-hub -ErrorAction SilentlyContinue
if (-not $rs -and $PSCmdlet.ShouldProcess('rs-hub', 'Forwarding ruleset')) {
    $rs = New-AzDnsForwardingRuleset -Name rs-hub -ResourceGroupName $rg -Location $loc -DnsResolverOutboundEndpoint @{ id = $out.Id } -Tag $tags
}
if ($PSCmdlet.ShouldProcess($OnPremDomain, 'Forwarding rule to on-premises DNS')) {
    $targets = foreach ($ip in $OnPremDns) { New-AzDnsResolverTargetDnsServerObject -IPAddress $ip.IPAddressToString -Port 53 }
    New-AzDnsForwardingRulesetForwardingRule -ResourceGroupName $rg -DnsForwardingRulesetName rs-hub -Name corp `
        -DomainName $OnPremDomain -ForwardingRuleState Enabled -TargetDnsServer $targets | Out-Null
}
if (-not (Get-AzDnsForwardingRulesetVirtualNetworkLink -DnsForwardingRulesetName rs-hub -ResourceGroupName $rg -Name link-hub -ErrorAction SilentlyContinue) -and
    $PSCmdlet.ShouldProcess($VNetName, 'Link ruleset')) {
    New-AzDnsForwardingRulesetVirtualNetworkLink -DnsForwardingRulesetName rs-hub -ResourceGroupName $rg `
        -VirtualNetworkLinkName link-hub -VirtualNetworkId $vnet.Id | Out-Null
}
Get-AzDnsResolverInboundEndpoint -DnsResolverName dnspr-hub -ResourceGroupName $rg |
    Select-Object Name, @{ n = 'IP'; e = { $_.IPConfiguration[0].PrivateIPAddress } }, ProvisioningState
Get-AzDnsForwardingRulesetForwardingRule -ResourceGroupName $rg -DnsForwardingRulesetName rs-hub |
    Select-Object Name, DomainName, ForwardingRuleState, @{ n = 'Targets'; e = { ($_.TargetDnsServer.IPAddress) -join ',' } }
