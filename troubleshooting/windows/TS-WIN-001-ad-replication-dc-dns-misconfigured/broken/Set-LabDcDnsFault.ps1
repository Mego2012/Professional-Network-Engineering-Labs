<#
.SYNOPSIS
    Reproduces TS-WIN-001: points a domain controller's DNS client at an external resolver.

.DESCRIPTION
    Lab-only fault injection. Replaces the DNS server list on the given interface of
    the local domain controller with the simulated ISP resolver (198.51.100.53,
    RFC 5737 documentation space). The DC can then no longer resolve
    <DSA-GUID>._msdcs.corp.example.com, and inbound replication fails with
    error 8524. The current settings are exported to JSON first so the change can
    be reverted with ..\fixed\Repair-DcDnsClient.ps1.

.PARAMETER InterfaceAlias
    Network adapter of the domain controller (default 'Ethernet').

.PARAMETER WrongDnsServer
    Resolver to inject. Defaults to the simulated ISP resolver.

.PARAMETER BackupPath
    Where to save the current DNS client settings.

.EXAMPLE
    .\Set-LabDcDnsFault.ps1 -WhatIf
    Shows what would change without changing anything.

.NOTES
    Run on DC02 in an isolated lab only. Static review; not executed on a lab host.
#>
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param(
    [string]$InterfaceAlias = 'Ethernet',
    [ipaddress]$WrongDnsServer = '198.51.100.53',
    [string]$BackupPath = (Join-Path -Path $env:TEMP -ChildPath 'DnsClient-before-TS-WIN-001.json')
)

$current = Get-DnsClientServerAddress -InterfaceAlias $InterfaceAlias -AddressFamily IPv4
[pscustomobject]@{
    ComputerName    = $env:COMPUTERNAME
    InterfaceAlias  = $InterfaceAlias
    ServerAddresses = $current.ServerAddresses
    SavedAt         = (Get-Date).ToString('s')
} | ConvertTo-Json | Set-Content -Path $BackupPath -Encoding UTF8
Write-Verbose "Saved current DNS client settings to $BackupPath"

if ($PSCmdlet.ShouldProcess("$env:COMPUTERNAME/$InterfaceAlias", "Set DNS servers to $WrongDnsServer")) {
    Set-DnsClientServerAddress -InterfaceAlias $InterfaceAlias -ServerAddresses $WrongDnsServer.IPAddressToString
    Clear-DnsClientCache
    Write-Warning 'Fault injected: this DC now resolves names only through the ISP resolver.'
}
