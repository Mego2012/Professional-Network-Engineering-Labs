#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Reverts the SET, adapter policy and metering changes of lab win-lab-04-04-03-hyperv-set-teaming-and-qos.

.DESCRIPTION
    -Scope VM   : removes port ACLs, resets guards/bandwidth/teaming on VM-WEB01's adapters, disables
                  resource metering and removes the IOPS limit. Keeps the VM.
    -Scope Host : additionally removes host vNICs Mgmt and LM and the SET switch, then puts
                  -ManagementIP back on the first adapter. Run from the VM console.

.PARAMETER Scope
    VM or Host.

.PARAMETER VMName
    Default VM-WEB01.

.PARAMETER Adapter
    First adapter that receives the management IP after the switch is removed. Default Ethernet.

.PARAMETER ManagementIP
    Default 10.0.100.61.

.EXAMPLE
    .\Remove-LabSetConfiguration.ps1 -Scope Host -WhatIf

.NOTES
    Lab: win-lab-04-04-03-hyperv-set-teaming-and-qos. Static review only - not executed.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory)][ValidateSet('VM', 'Host')][string]$Scope,
    [ValidatePattern('^[A-Za-z0-9-]{1,15}$')][string]$VMName = 'VM-WEB01',
    [string]$Adapter = 'Ethernet',
    [ipaddress]$ManagementIP = '10.0.100.61'
)

$ErrorActionPreference = 'Stop'

if (Get-VM -Name $VMName -ErrorAction SilentlyContinue) {
    if ($PSCmdlet.ShouldProcess($VMName, 'Remove ACLs, reset adapter policy, metering and IOPS limit')) {
        Get-VMNetworkAdapterAcl -VMName $VMName | Remove-VMNetworkAdapterAcl
        Get-VMNetworkAdapter -VMName $VMName |
            Set-VMNetworkAdapter -AllowTeaming Off -DhcpGuard Off -RouterGuard Off -MaximumBandwidth 0
        Disable-VMResourceMetering -VMName $VMName
        Get-VMHardDiskDrive -VMName $VMName | Set-VMHardDiskDrive -MaximumIOPS 0
    }
}

if ($Scope -eq 'Host') {
    foreach ($n in 'LM', 'Mgmt') {
        if ((Get-VMNetworkAdapter -ManagementOS -Name $n -ErrorAction SilentlyContinue) -and
            $PSCmdlet.ShouldProcess($n, 'Remove host vNIC')) {
            Remove-VMNetworkAdapter -ManagementOS -Name $n
        }
    }
    if ((Get-VMSwitch -Name SETswitch -ErrorAction SilentlyContinue) -and $PSCmdlet.ShouldProcess('SETswitch', 'Remove SET switch')) {
        Get-VMNetworkAdapter -VMName * | Where-Object SwitchName -eq 'SETswitch' | Disconnect-VMNetworkAdapter
        Remove-VMSwitch -Name SETswitch -Force
        New-NetIPAddress -InterfaceAlias $Adapter -IPAddress $ManagementIP.IPAddressToString -PrefixLength 24 `
            -DefaultGateway 10.0.100.1 | Out-Null
        Set-DnsClientServerAddress -InterfaceAlias $Adapter -ServerAddresses 10.0.100.10
    }
}
