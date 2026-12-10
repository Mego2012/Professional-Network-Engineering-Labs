#Requires -Version 5.1
<#
.SYNOPSIS
    Renews DHCPv4/DHCPv6 on CL01 and checks the result against the lab 03-02-02 design.

.DESCRIPTION
    Optionally renews the leases (ipconfig /renew and /renew6), then reports address, gateway,
    lease length, DNS suffix, DHCPv6 address origin and IPv6 DNS server as Pass/Fail objects.

.PARAMETER InterfaceAlias
    Client interface (default Ethernet).

.PARAMETER Renew
    Release/renew before checking (changes the client state, honours -WhatIf).

.EXAMPLE
    .\Test-DhcpLabClient.ps1 -Renew -WhatIf

.NOTES
    Lab: win-lab-03-02-02-dhcp-multiscope-policies-ipv6. Static review only - not executed on an emulator.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$InterfaceAlias = 'Ethernet',
    [switch]$Renew
)

if ($Renew -and $PSCmdlet.ShouldProcess($InterfaceAlias, 'Release and renew DHCPv4 and DHCPv6 leases')) {
    & ipconfig.exe /release $InterfaceAlias | Out-Null
    & ipconfig.exe /renew $InterfaceAlias | Out-Null
    & ipconfig.exe /renew6 $InterfaceAlias | Out-Null
}

function New-Result {
    param([string]$Check, [bool]$Ok, [string]$Detail)
    [pscustomobject]@{ Check = $Check; Result = $(if ($Ok) { 'Pass' } else { 'Fail' }); Detail = $Detail }
}

$cfg = Get-NetIPConfiguration -InterfaceAlias $InterfaceAlias
$v4 = Get-NetIPAddress -InterfaceAlias $InterfaceAlias -AddressFamily IPv4 | Where-Object PrefixOrigin -eq 'Dhcp' | Select-Object -First 1
$gw = $cfg.IPv4DefaultGateway.NextHop
New-Result 'IPv4 from DHCP' ([bool]$v4 -and $v4.IPAddress -match '^10\.0\.1[01]\.') "$($v4.IPAddress) / gw $gw"

$wmi = Get-CimInstance -ClassName Win32_NetworkAdapterConfiguration -Filter 'DHCPEnabled = TRUE AND IPEnabled = TRUE' |
    Where-Object { $_.IPAddress -contains $v4.IPAddress }
if ($wmi -and $wmi.DHCPLeaseObtained -and $wmi.DHCPLeaseExpires) {
    $days = [math]::Round(($wmi.DHCPLeaseExpires - $wmi.DHCPLeaseObtained).TotalDays, 1)
    New-Result 'IPv4 lease length' ($days -ge 7) "$days days (expect 8 from Corp-Windows policy)"
    New-Result 'DHCP server' ($wmi.DHCPServer -eq '10.0.100.21') $wmi.DHCPServer
}
else { New-Result 'IPv4 lease length' $false 'lease information not available' }

$suffix = (Get-DnsClient -InterfaceAlias $InterfaceAlias).ConnectionSpecificSuffix
New-Result 'DNS suffix' ($suffix -eq 'corp.example.com') $suffix

$v6 = Get-NetIPAddress -InterfaceAlias $InterfaceAlias -AddressFamily IPv6 -ErrorAction SilentlyContinue |
    Where-Object { $_.IPAddress -like '2001:db8:0:10:*' }
$dhcp6 = $v6 | Where-Object PrefixOrigin -eq 'Dhcp' | Select-Object -First 1
New-Result 'IPv6 from DHCPv6' ([bool]$dhcp6) "$(($v6 | ForEach-Object { "$($_.IPAddress) ($($_.PrefixOrigin))" }) -join ', ')"

$dns6 = (Get-DnsClientServerAddress -InterfaceAlias $InterfaceAlias -AddressFamily IPv6).ServerAddresses
New-Result 'IPv6 DNS server' ($dns6 -contains '2001:db8:0:100::10') ($dns6 -join ', ')
