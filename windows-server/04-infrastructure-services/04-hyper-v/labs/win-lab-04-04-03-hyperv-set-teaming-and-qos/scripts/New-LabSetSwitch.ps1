#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Converges HV01's two NICs into a Switch Embedded Teaming (SET) switch with tagged host vNICs and bandwidth weights.

.DESCRIPTION
    - Creates SET switch 'SETswitch' on two adapters (-EnableEmbeddedTeaming, weight-based minimum bandwidth,
      no default management vNIC).
    - Sets the team load-balancing algorithm (HyperVPort by default).
    - Adds host vNICs 'Mgmt' (VLAN 100) and 'LM' (VLAN 120), assigns their addresses, and sets
      minimum bandwidth weights (Mgmt 10, LM 40, default flow 50).
    - Maps vNIC LM to the second team member (affinity) so it prefers that NIC while both are up.
    Run from the VM console: the management IP moves from the NIC to vEthernet (Mgmt).

.PARAMETER Adapter
    Two physical (in the lab: HV01 virtual) adapters. Default 'Ethernet','Ethernet 2'.

.PARAMETER ManagementIP
    Address of vEthernet (Mgmt) in 10.0.100.0/24.

.PARAMETER MigrationIP
    Address of vEthernet (LM) in 10.0.120.0/24.

.PARAMETER LoadBalancingAlgorithm
    HyperVPort (default) or Dynamic.

.EXAMPLE
    .\New-LabSetSwitch.ps1 -ManagementIP 10.0.100.61 -MigrationIP 10.0.120.61 -WhatIf

.NOTES
    Lab: win-lab-04-04-03-hyperv-set-teaming-and-qos. SET on virtual NICs of a nested host is a lab
    technique only. Static review only - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateCount(2, 8)][string[]]$Adapter = @('Ethernet', 'Ethernet 2'),
    [Parameter(Mandatory)][ipaddress]$ManagementIP,
    [Parameter(Mandatory)][ipaddress]$MigrationIP,
    [ipaddress]$Gateway = '10.0.100.1',
    [ipaddress]$DnsServer = '10.0.100.10',
    [ValidateSet('HyperVPort', 'Dynamic')][string]$LoadBalancingAlgorithm = 'HyperVPort'
)

$ErrorActionPreference = 'Stop'
$sw = 'SETswitch'

if (-not (Get-VMSwitch -Name $sw -ErrorAction SilentlyContinue)) {
    if ($PSCmdlet.ShouldProcess(($Adapter -join ', '), "Create SET switch $sw")) {
        New-VMSwitch -Name $sw -NetAdapterName $Adapter -EnableEmbeddedTeaming $true `
            -AllowManagementOS $false -MinimumBandwidthMode Weight | Out-Null
    }
}
if ($PSCmdlet.ShouldProcess($sw, "Load balancing $LoadBalancingAlgorithm, default flow weight 50")) {
    Set-VMSwitchTeam -Name $sw -LoadBalancingAlgorithm $LoadBalancingAlgorithm
    Set-VMSwitch -Name $sw -DefaultFlowMinimumBandwidthWeight 50
}

$vnics = @(
    @{ Name = 'Mgmt'; Vlan = 100; IP = $ManagementIP; Weight = 10; Gw = $true },
    @{ Name = 'LM'; Vlan = 120; IP = $MigrationIP; Weight = 40; Gw = $false }
)
foreach ($v in $vnics) {
    if (-not (Get-VMNetworkAdapter -ManagementOS -Name $v.Name -ErrorAction SilentlyContinue) -and
        $PSCmdlet.ShouldProcess($v.Name, "Add host vNIC on $sw")) {
        Add-VMNetworkAdapter -ManagementOS -Name $v.Name -SwitchName $sw
    }
    if ($PSCmdlet.ShouldProcess($v.Name, "VLAN $($v.Vlan), weight $($v.Weight), IP $($v.IP)")) {
        Set-VMNetworkAdapterVlan -ManagementOS -VMNetworkAdapterName $v.Name -Access -VlanId $v.Vlan
        Set-VMNetworkAdapter -ManagementOS -Name $v.Name -MinimumBandwidthWeight $v.Weight
        $alias = "vEthernet ($($v.Name))"
        if (-not (Get-NetIPAddress -InterfaceAlias $alias -IPAddress $v.IP.IPAddressToString -ErrorAction SilentlyContinue)) {
            if ($v.Gw) {
                New-NetIPAddress -InterfaceAlias $alias -IPAddress $v.IP.IPAddressToString -PrefixLength 24 `
                    -DefaultGateway $Gateway.IPAddressToString | Out-Null
                Set-DnsClientServerAddress -InterfaceAlias $alias -ServerAddresses $DnsServer.IPAddressToString
            }
            else {
                New-NetIPAddress -InterfaceAlias $alias -IPAddress $v.IP.IPAddressToString -PrefixLength 24 | Out-Null
                Set-DnsClient -InterfaceAlias $alias -RegisterThisConnectionsAddress $false
            }
        }
    }
}

if ($PSCmdlet.ShouldProcess('LM', "Affinitize to team member $($Adapter[1])")) {
    Set-VMNetworkAdapterTeamMapping -ManagementOS -VMNetworkAdapterName LM -PhysicalNetAdapterName $Adapter[1]
}

Get-VMSwitchTeam -Name $sw -ErrorAction SilentlyContinue | Format-List Name, NetAdapterInterfaceDescription, TeamingMode, LoadBalancingAlgorithm
Get-VMNetworkAdapter -ManagementOS | Format-Table Name, SwitchName, BandwidthPercentage, Status
