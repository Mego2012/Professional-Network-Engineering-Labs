<#
.SYNOPSIS
    Turns RTR01 into a simple LAN router between the HQ and BR1 lab segments.

.DESCRIPTION
    Implements Task 1 of lab win-lab-02-04-sites-fsmo-replication. Run on RTR01
    (Windows Server, two NICs) as local administrator.
      * Renames the NICs to HQ and BR1 based on their MAC addresses (pass them in).
      * Assigns 10.0.100.1/24 (HQ) and 10.1.100.1/24 (BR1).
      * Installs the Routing role service and configures RRAS for LAN routing only
        (Install-RemoteAccess -VpnType RoutingOnly), which enables IPv4 forwarding.
      * Allows ICMPv4 echo for lab testing.
    RTR01 also answers NTP for the PDC emulator if the W32Time server is enabled
    (optional, see lab README).

.PARAMETER HqMacAddress
    MAC address of the NIC on LAB-SW (HQ), format 00-15-5D-xx-xx-xx.

.PARAMETER Br1MacAddress
    MAC address of the NIC on BR1-SW.

.EXAMPLE
    .\Initialize-LabRouter.ps1 -HqMacAddress 00-15-5D-00-64-01 -Br1MacAddress 00-15-5D-01-64-01 -WhatIf

.NOTES
    Lab: win-lab-02-04-sites-fsmo-replication. Validation status: static review.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^([0-9A-Fa-f]{2}-){5}[0-9A-Fa-f]{2}$')]
    [string]$HqMacAddress,

    [Parameter(Mandatory)]
    [ValidatePattern('^([0-9A-Fa-f]{2}-){5}[0-9A-Fa-f]{2}$')]
    [string]$Br1MacAddress
)

#Requires -RunAsAdministrator
$ErrorActionPreference = 'Stop'

$plan = @(
    @{ Mac = $HqMacAddress; Name = 'HQ'; IP = '10.0.100.1' }
    @{ Mac = $Br1MacAddress; Name = 'BR1'; IP = '10.1.100.1' }
)

foreach ($p in $plan) {
    $nic = Get-NetAdapter | Where-Object { $_.MacAddress -eq $p.Mac.ToUpperInvariant() }
    if (-not $nic) { throw "No adapter with MAC $($p.Mac)." }
    if ($nic.Name -ne $p.Name -and $PSCmdlet.ShouldProcess($nic.Name, "Rename adapter to $($p.Name)")) {
        Rename-NetAdapter -Name $nic.Name -NewName $p.Name
    }
    $alias = if ($WhatIfPreference) { $nic.Name } else { $p.Name }
    $has = (Get-NetIPAddress -InterfaceAlias $alias -AddressFamily IPv4 -ErrorAction SilentlyContinue).IPAddress
    if ($has -notcontains $p.IP -and $PSCmdlet.ShouldProcess($alias, "Assign $($p.IP)/24")) {
        Set-NetIPInterface -InterfaceAlias $alias -AddressFamily IPv4 -Dhcp Disabled
        New-NetIPAddress -InterfaceAlias $alias -IPAddress $p.IP -PrefixLength 24 | Out-Null
    }
}

if (-not (Get-WindowsFeature -Name Routing).Installed -and $PSCmdlet.ShouldProcess('Routing', 'Install role service')) {
    Install-WindowsFeature -Name Routing -IncludeManagementTools | Out-Null
}
if ($PSCmdlet.ShouldProcess('RemoteAccess', 'Configure LAN routing only')) {
    Install-RemoteAccess -VpnType RoutingOnly -ErrorAction SilentlyContinue
}
if ($PSCmdlet.ShouldProcess('ICMPv4 echo', 'Enable firewall rule')) {
    Enable-NetFirewallRule -Name 'FPS-ICMP4-ERQ-In' -ErrorAction SilentlyContinue
}

Get-NetIPInterface -AddressFamily IPv4 | Where-Object InterfaceAlias -in 'HQ', 'BR1' |
    Select-Object InterfaceAlias, Forwarding, ConnectionState
