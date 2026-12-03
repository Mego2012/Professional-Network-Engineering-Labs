<#
.SYNOPSIS
    Emergency re-IP of a failed-over replica through PowerShell Direct (TS-VBR-005 workaround).

.DESCRIPTION
    Use only during a real failover when there is no time to undo, fix the re-IP rule and fail over again.
    Run on the DR Hyper-V host (HV02) as a Hyper-V administrator. PowerShell Direct (Invoke-Command -VMName)
    talks to the guest through the VM bus, so it works even though the guest network is unreachable.
    Guest credentials are requested with Get-Credential (local or domain admin of the guest).
    The script replaces the IPv4 address, default gateway and DNS servers of the guest's first connected
    adapter and re-registers the guest in DNS. Fix the re-IP rule in the replication job afterwards.

.PARAMETER VMName
    Replica VM name on the host (for example APP01_replica).

.PARAMETER IPAddress
    New IPv4 address (for example 10.1.100.51).

.PARAMETER PrefixLength
    Prefix length (default 24).

.PARAMETER Gateway
    New default gateway (default 10.1.100.1).

.PARAMETER DnsServer
    New DNS servers (default 10.1.100.10, 10.0.100.10).

.EXAMPLE
    .\Set-ReplicaGuestIp.ps1 -VMName APP01_replica -IPAddress 10.1.100.51 -WhatIf

.NOTES
    Ticket: TS-VBR-005. Validation status: static review.
    Veeam PowerShell reference: https://helpcenter.veeam.com/docs/vbr/powershell/
    Uses Hyper-V PowerShell Direct (Windows Server 2016+ host and guest).
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory)]
    [string]$VMName,

    [Parameter(Mandatory)]
    [ValidatePattern('^\d{1,3}(\.\d{1,3}){3}$')]
    [string]$IPAddress,

    [ValidateRange(8, 30)]
    [int]$PrefixLength = 24,

    [ValidatePattern('^\d{1,3}(\.\d{1,3}){3}$')]
    [string]$Gateway = '10.1.100.1',

    [string[]]$DnsServer = @('10.1.100.10', '10.0.100.10')
)

#Requires -RunAsAdministrator
$ErrorActionPreference = 'Stop'

$vm = Get-VM -Name $VMName
if ($vm.State -ne 'Running') { throw "$VMName is not running (state $($vm.State))." }

if ($PSCmdlet.ShouldProcess($VMName, "Set guest IPv4 $IPAddress/$PrefixLength, GW $Gateway, DNS $($DnsServer -join ', ')")) {
    $guestCred = Get-Credential -Message "Administrator account inside $VMName"
    Invoke-Command -VMName $VMName -Credential $guestCred -ScriptBlock {
        param($ip, $prefix, $gw, $dns)
        $nic = Get-NetAdapter | Where-Object Status -eq 'Up' | Select-Object -First 1
        Get-NetIPAddress -InterfaceIndex $nic.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue |
            Remove-NetIPAddress -Confirm:$false
        Get-NetRoute -InterfaceIndex $nic.ifIndex -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue |
            Remove-NetRoute -Confirm:$false
        New-NetIPAddress -InterfaceIndex $nic.ifIndex -IPAddress $ip -PrefixLength $prefix -DefaultGateway $gw | Out-Null
        Set-DnsClientServerAddress -InterfaceIndex $nic.ifIndex -ServerAddresses $dns
        Register-DnsClient
        Get-NetIPConfiguration -InterfaceIndex $nic.ifIndex
    } -ArgumentList $IPAddress, $PrefixLength, $Gateway, $DnsServer
}
