<#
.SYNOPSIS
    Reproduces TS-WIN-007: removes a DHCP server's authorization from Active Directory.

.DESCRIPTION
    Lab-only fault injection. Removes DHCP02 from the list of authorized DHCP servers
    stored in the configuration partition (CN=NetServices,CN=Services). The domain-
    joined DHCP Server service detects this (at start and periodically) and stops
    leasing addresses, logging event 1046.

.PARAMETER DnsName
    FQDN of the DHCP server to de-authorize.

.PARAMETER IPAddress
    Its IPv4 address as registered in AD.

.EXAMPLE
    .\Set-LabDhcpUnauthorized.ps1 -WhatIf

.NOTES
    Requires Enterprise Admins (configuration partition) and the DhcpServer module.
    Static review; not executed on a lab host.
#>
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param(
    [string]$DnsName = 'dhcp02.corp.example.com',
    [ipaddress]$IPAddress = '10.0.100.13'
)

if ($PSCmdlet.ShouldProcess($DnsName, 'Remove DHCP server authorization from AD')) {
    Remove-DhcpServerInDC -DnsName $DnsName -IPAddress $IPAddress.IPAddressToString
    Restart-Service -Name DHCPServer -ErrorAction SilentlyContinue
}
Get-DhcpServerInDC
