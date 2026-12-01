<#
.SYNOPSIS
    Corrects TS-WIN-005: restores the DomainAuthenticated profile on a server NIC.

.DESCRIPTION
    Verifies that a domain controller is reachable (DNS SRV lookup and LDAP port),
    then restarts Network Location Awareness so the NIC is re-identified as
    DomainAuthenticated. Optionally sets the Hyper-V automatic start delay of the
    server VM so it boots after the DC (run on the Hyper-V host with -HyperVHost).
    The firewall rule scope is intentionally left Domain-only.

.PARAMETER InterfaceAlias
    NIC to check.

.PARAMETER DomainName
    AD DNS domain.

.PARAMETER HyperVHost
    When set, configure VM start delays on this Hyper-V host instead.

.EXAMPLE
    .\Repair-DomainNetworkProfile.ps1 -WhatIf
    .\Repair-DomainNetworkProfile.ps1 -HyperVHost HV01 -WhatIf

.NOTES
    Static review; not executed on a lab host.
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [string]$InterfaceAlias = 'Ethernet',
    [string]$DomainName = 'corp.example.com',
    [string]$HyperVHost,
    [string]$ServerVmName = 'SRV-FS01',
    [int]$StartDelaySeconds = 180
)

if ($HyperVHost) {
    if ($PSCmdlet.ShouldProcess("$HyperVHost/$ServerVmName", "Automatic start delay $StartDelaySeconds s")) {
        Set-VM -ComputerName $HyperVHost -Name $ServerVmName -AutomaticStartDelay $StartDelaySeconds
    }
    return
}

$srv = Resolve-DnsName -Name "_ldap._tcp.dc._msdcs.$DomainName" -Type SRV -ErrorAction Stop |
    Where-Object Type -eq 'SRV' | Select-Object -First 1
$ldap = Test-NetConnection -ComputerName $srv.NameTarget -Port 389 -WarningAction SilentlyContinue
if (-not $ldap.TcpTestSucceeded) {
    throw "Domain controller $($srv.NameTarget) not reachable on LDAP; fix connectivity first."
}

if ($PSCmdlet.ShouldProcess('NlaSvc', 'Restart Network Location Awareness')) {
    Restart-Service -Name NlaSvc -Force
    Start-Sleep -Seconds 15
}

Get-NetConnectionProfile -InterfaceAlias $InterfaceAlias | Select-Object InterfaceAlias, Name, NetworkCategory
Get-NetFirewallRule -Name 'FPS-SMB-In-TCP' | Select-Object Name, Enabled, Profile, Action
