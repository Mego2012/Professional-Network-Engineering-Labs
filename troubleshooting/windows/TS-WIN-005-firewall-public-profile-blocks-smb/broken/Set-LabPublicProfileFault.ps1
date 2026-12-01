<#
.SYNOPSIS
    Reproduces TS-WIN-005: file server NIC classified as Public, SMB rule Domain-only.

.DESCRIPTION
    Lab-only fault injection on SRV-FS01:
      1. Restricts the built-in "File and Printer Sharing (SMB-In)" rule to the
         Domain profile (as the corporate baseline does).
      2. Simulates the boot-time race in which Network Location Awareness (NLA)
         cannot reach a DC: the DNS client is temporarily pointed at an address with
         no DNS server, NLA is restarted (profile becomes Public), and the original
         DNS servers are restored WITHOUT restarting NLA, so the NIC stays Public.

.PARAMETER InterfaceAlias
    File server NIC.

.EXAMPLE
    .\Set-LabPublicProfileFault.ps1 -WhatIf

.NOTES
    Isolated lab only. Static review; not executed on a lab host.
#>
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param(
    [string]$InterfaceAlias = 'Ethernet'
)

if ($PSCmdlet.ShouldProcess('FPS-SMB-In-TCP', 'Restrict to Domain profile')) {
    Set-NetFirewallRule -Name 'FPS-SMB-In-TCP' -Profile Domain -Enabled True
}

$original = (Get-DnsClientServerAddress -InterfaceAlias $InterfaceAlias -AddressFamily IPv4).ServerAddresses
if ($PSCmdlet.ShouldProcess($InterfaceAlias, 'Force NLA to re-detect the network without a reachable DC')) {
    Set-DnsClientServerAddress -InterfaceAlias $InterfaceAlias -ServerAddresses '192.0.2.53'
    Restart-Service -Name NlaSvc -Force
    Start-Sleep -Seconds 20
    Set-DnsClientServerAddress -InterfaceAlias $InterfaceAlias -ServerAddresses $original
    Get-NetConnectionProfile -InterfaceAlias $InterfaceAlias | Select-Object InterfaceAlias, NetworkCategory
}
