<#
.SYNOPSIS
    Configures the five NICs of a file-server cluster node (SRV-FSN01 or SRV-FSN02)
    for project 09-windows-server-high-availability.

.DESCRIPTION
    Physical NIC to switch-port mapping (rename the adapters first or pass -NicMap):
        CLIENT1  -> HQ-CSW1 Gi1/0|Gi1/2  VLAN 100 \ LBFO team "CLIENT", SwitchIndependent,
        CLIENT2  -> HQ-CSW2 Gi1/0|Gi1/2  VLAN 100 /  Dynamic; 10.0.100.21|22/24, gw 10.0.100.1
        ISCSI-A  -> HQ-CSW1 Gi1/1|Gi1/3  VLAN 110    10.0.110.21|22/24, no gateway, jumbo
        ISCSI-B  -> HQ-CSW2 Gi1/1|Gi1/3  VLAN 111    10.0.111.21|22/24, no gateway, jumbo
        CLUSTER  -> HQ-CSW1 Gi2/3|Gi3/0  VLAN 120    10.0.120.21|22/24, no gateway

    iSCSI NICs are NEVER teamed - MPIO provides their redundancy. Only the CLIENT
    network registers in DNS; iSCSI and CLUSTER have NetBIOS and DNS registration
    disabled, and File/Printer sharing unbound, so clients never try those paths.
    LBFO is supported for non-Hyper-V workloads on Windows Server 2022; Hyper-V hosts
    use SET instead (Enable-HyperVReplica.ps1).

    Static review only - not executed on an emulator.

.PARAMETER NodeNumber
    1 for SRV-FSN01, 2 for SRV-FSN02 (last octet becomes 20 + NodeNumber).

.EXAMPLE
    .\Set-ClusterNodeNetwork.ps1 -NodeNumber 1 -WhatIf
#>
#Requires -Version 5.1
#Requires -RunAsAdministrator
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory = $true)]
    [ValidateRange(1, 2)]
    [int]$NodeNumber,

    [ValidateRange(1500, 9014)]
    [int]$JumboPacket = 9014
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$octet = 20 + $NodeNumber

function Set-NicAddress {
    [CmdletBinding(SupportsShouldProcess = $true)]
    param([string]$Alias, [string]$Address, [string]$Gateway, [switch]$Isolated)
    $idx = (Get-NetAdapter -Name $Alias).ifIndex
    if ($PSCmdlet.ShouldProcess($Alias, "Address $Address/24 $(if ($Gateway) { "gw $Gateway" } else { 'no gateway' })")) {
        Set-NetIPInterface -InterfaceIndex $idx -Dhcp Disabled
        Get-NetIPAddress -InterfaceIndex $idx -AddressFamily IPv4 -ErrorAction SilentlyContinue | Remove-NetIPAddress -Confirm:$false
        if ($Gateway) {
            New-NetIPAddress -InterfaceIndex $idx -IPAddress $Address -PrefixLength 24 -DefaultGateway $Gateway | Out-Null
        }
        else {
            New-NetIPAddress -InterfaceIndex $idx -IPAddress $Address -PrefixLength 24 | Out-Null
        }
    }
    if ($Isolated -and $PSCmdlet.ShouldProcess($Alias, 'Disable DNS registration, NetBIOS, file sharing binding')) {
        Set-DnsClient -InterfaceIndex $idx -RegisterThisConnectionsAddress $false
        Disable-NetAdapterBinding -Name $Alias -ComponentID ms_server
        $cfg = Get-CimInstance -ClassName Win32_NetworkAdapterConfiguration -Filter "InterfaceIndex = $idx"
        Invoke-CimMethod -InputObject $cfg -MethodName SetTcpipNetbios -Arguments @{ TcpipNetbiosOptions = [uint32]2 } | Out-Null
    }
}

# 1. Team the two client NICs
if (-not (Get-NetLbfoTeam -Name 'CLIENT' -ErrorAction SilentlyContinue) -and
    $PSCmdlet.ShouldProcess('CLIENT1, CLIENT2', 'Create LBFO team CLIENT (SwitchIndependent, Dynamic)')) {
    New-NetLbfoTeam -Name 'CLIENT' -TeamMembers 'CLIENT1', 'CLIENT2' -TeamingMode SwitchIndependent `
        -LoadBalancingAlgorithm Dynamic -Confirm:$false | Out-Null
    Start-Sleep -Seconds 10
}
Set-NicAddress -Alias 'CLIENT' -Address "10.0.100.$octet" -Gateway '10.0.100.1'
if ($PSCmdlet.ShouldProcess('CLIENT', 'DNS servers 10.0.100.11, 10.0.100.12')) {
    Set-DnsClientServerAddress -InterfaceAlias 'CLIENT' -ServerAddresses '10.0.100.11', '10.0.100.12'
}

# 2. Storage and cluster networks
Set-NicAddress -Alias 'ISCSI-A' -Address "10.0.110.$octet" -Isolated
Set-NicAddress -Alias 'ISCSI-B' -Address "10.0.111.$octet" -Isolated
Set-NicAddress -Alias 'CLUSTER' -Address "10.0.120.$octet" -Isolated

foreach ($nic in 'ISCSI-A', 'ISCSI-B') {
    if ($PSCmdlet.ShouldProcess($nic, "Jumbo packet $JumboPacket")) {
        Set-NetAdapterAdvancedProperty -Name $nic -RegistryKeyword '*JumboPacket' -RegistryValue $JumboPacket
    }
}

Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.InterfaceAlias -in 'CLIENT', 'ISCSI-A', 'ISCSI-B', 'CLUSTER' } |
    Select-Object InterfaceAlias, IPAddress, PrefixLength | Format-Table -AutoSize | Out-String | Write-Output
Write-Output 'Verify jumbo end to end: ping -f -l 8972 10.0.110.30 (and 10.0.111.30)'
