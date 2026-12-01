<#
.SYNOPSIS
    Supports TS-INT-003: lets the domain controllers resolve Internet names for branch clients.

.DESCRIPTION
    After branch clients are pointed at the domain controllers for DNS, the DCs must
    resolve Internet names on their behalf. This script adds the ISP resolver as a
    forwarder on each DNS server (DCs), keeping root hints as fallback, and tests both
    an internal SRV record and an external name.

.PARAMETER DnsServer
    DNS servers (DCs) to configure.

.PARAMETER Forwarder
    ISP resolver used as forwarder.

.EXAMPLE
    .\Set-DcDnsForwarder.ps1 -WhatIf

.NOTES
    Requires the DnsServer module. Static review; not executed on a lab host.
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [string[]]$DnsServer = @('DC01', 'DC02'),
    [string]$Forwarder = '198.51.100.53'
)

foreach ($server in $DnsServer) {
    $existing = (Get-DnsServerForwarder -ComputerName $server).IPAddress.IPAddressToString
    if ($existing -notcontains $Forwarder) {
        if ($PSCmdlet.ShouldProcess($server, "Add forwarder $Forwarder")) {
            Add-DnsServerForwarder -ComputerName $server -IPAddress $Forwarder
        }
    }
    Resolve-DnsName -Name '_ldap._tcp.dc._msdcs.corp.example.com' -Type SRV -Server $server |
        Where-Object Type -eq 'SRV' | Select-Object NameTarget, Port
    Resolve-DnsName -Name 'www.example.net' -Server $server -ErrorAction SilentlyContinue |
        Select-Object Name, Type, IPAddress
}
