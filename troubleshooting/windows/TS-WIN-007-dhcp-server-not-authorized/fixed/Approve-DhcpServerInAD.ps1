<#
.SYNOPSIS
    Corrects TS-WIN-007: authorizes a DHCP server in Active Directory and verifies leasing.

.DESCRIPTION
    Adds the DHCP server to the authorized list (Add-DhcpServerInDC), clears the
    Server Manager post-install flag that keeps showing the "complete DHCP
    configuration" notification, creates the DHCP security groups if missing,
    restarts the service and shows scope statistics.

.PARAMETER DnsName
    FQDN of the DHCP server.

.PARAMETER IPAddress
    IPv4 address to register.

.EXAMPLE
    .\Approve-DhcpServerInAD.ps1 -WhatIf

.NOTES
    Must run with Enterprise Admins rights (or delegated rights on
    CN=NetServices,CN=Services,CN=Configuration). Static review; not executed.
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [string]$DnsName = 'dhcp02.corp.example.com',
    [ipaddress]$IPAddress = '10.0.100.13'
)

if ($PSCmdlet.ShouldProcess($DnsName, 'Authorize DHCP server in AD')) {
    Add-DhcpServerInDC -DnsName $DnsName -IPAddress $IPAddress.IPAddressToString
}

if ($PSCmdlet.ShouldProcess($DnsName, 'Create DHCP security groups and mark post-install complete')) {
    Add-DhcpServerSecurityGroup -ComputerName $DnsName
    Invoke-Command -ComputerName $DnsName -ScriptBlock {
        Set-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\ServerManager\Roles\12' -Name ConfigurationState -Value 2
        Restart-Service -Name DHCPServer
    }
}

Get-DhcpServerInDC | Where-Object DnsName -eq $DnsName
Get-DhcpServerv4ScopeStatistics -ComputerName $DnsName
