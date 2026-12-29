#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Releases and renews the client's DHCP lease and prints what the client received (lab 03-02-05).

.EXAMPLE
    .\Get-LabDhcpClientReport.ps1 -InterfaceAlias Ethernet

.NOTES
    Lab: win-lab-03-02-05-dhcp-scope-fault-hunt. Static review only - not executed by the authors.
#>
[CmdletBinding()]
param([string]$InterfaceAlias = 'Ethernet')

ipconfig /release "$InterfaceAlias" | Out-Null
ipconfig /renew "$InterfaceAlias" | Out-Null
$cfg = Get-NetIPConfiguration -InterfaceAlias $InterfaceAlias
$wmi = Get-CimInstance Win32_NetworkAdapterConfiguration | Where-Object { $_.InterfaceIndex -eq $cfg.InterfaceIndex }
[pscustomobject]@{
    MAC          = (Get-NetAdapter -Name $InterfaceAlias).MacAddress
    IPv4         = ($cfg.IPv4Address.IPAddress -join ', ')
    DhcpServer   = $wmi.DHCPServer
    Gateway      = ($cfg.IPv4DefaultGateway.NextHop -join ', ')
    DnsServers   = ($cfg.DNSServer | Where-Object AddressFamily -eq 2).ServerAddresses -join ', '
    DnsSuffix    = $wmi.DNSDomain
    LeaseExpires = $wmi.DHCPLeaseExpires
    Apipa        = [bool]($cfg.IPv4Address.IPAddress -like '169.254.*')
} | Format-List
