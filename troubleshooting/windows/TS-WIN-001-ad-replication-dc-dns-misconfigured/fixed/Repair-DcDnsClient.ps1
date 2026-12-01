<#
.SYNOPSIS
    Corrects TS-WIN-001: points a domain controller's DNS client at AD-integrated DNS.

.DESCRIPTION
    Sets the DNS server list of a domain controller to "partner DC first, own
    address second", ensures the DNS Server service forwards external names to the
    ISP resolver, re-registers the DC's DNS records (Netlogon) and triggers
    replication from all partners. Each step supports -WhatIf.

.PARAMETER InterfaceAlias
    Network adapter of the domain controller.

.PARAMETER DnsServers
    Ordered DNS server list for the DC's client (partner DC first).

.PARAMETER Forwarder
    External resolver used by the DNS Server role for Internet names.

.EXAMPLE
    .\Repair-DcDnsClient.ps1 -DnsServers 10.0.100.10, 10.1.100.10 -WhatIf

.NOTES
    Requires the DnsClient, DnsServer and ActiveDirectory modules and Domain Admin
    rights. Static review; not executed on a lab host.
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [string]$InterfaceAlias = 'Ethernet',
    [string[]]$DnsServers = @('10.0.100.10', '10.1.100.10'),
    [string]$Forwarder = '198.51.100.53'
)

if ($PSCmdlet.ShouldProcess("$env:COMPUTERNAME/$InterfaceAlias", "Set DNS servers to $($DnsServers -join ', ')")) {
    Set-DnsClientServerAddress -InterfaceAlias $InterfaceAlias -ServerAddresses $DnsServers
    Clear-DnsClientCache
}

$fwd = Get-DnsServerForwarder
if ($fwd.IPAddress.IPAddressToString -notcontains $Forwarder) {
    if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, "Add DNS Server forwarder $Forwarder")) {
        Add-DnsServerForwarder -IPAddress $Forwarder
    }
}

if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Re-register DC locator records (nltest /dsregdns)')) {
    & nltest.exe /dsregdns | Out-Null
    & ipconfig.exe /registerdns | Out-Null
}

if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Synchronise all naming contexts from all partners')) {
    & repadmin.exe /syncall $env:COMPUTERNAME /AdeP
}

# Report the result so the operator can verify immediately.
& repadmin.exe /showrepl $env:COMPUTERNAME /errorsonly
