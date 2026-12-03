<#
.SYNOPSIS
    Creates explicit Windows Defender Firewall rules for a Kaspersky Security Center Administration Server.

.DESCRIPTION
    KSC setup normally adds its own firewall exceptions. Explicit, named rules in one rule
    group make the design auditable and are required when local rules are not merged with
    GPO-managed rules. The script creates (or re-creates, if the port or scope changed):

      Rule                                   Port            Remote scope
      KSC - Network Agent TLS                TCP 13000       AgentSubnet
      KSC - Device shutdown notifications    UDP 13000       AgentSubnet
      KSC - Administration Console           TCP 13291       ConsoleSubnet
      KSC - Web Console and Open API         TCP 13299       ConsoleSubnet (only if -IncludeOpenApi)
      KSC - Web Console HTTPS                TCP WebConsolePort ConsoleSubnet (only if -IncludeWebConsole)
      KSC - Installation package download    TCP 8061        AgentSubnet  (only if -IncludePackagePublishing)
      KSC - Network Agent (no TLS, legacy)   TCP 14000       AgentSubnet  (only if -IncludeLegacyPort)

    Verify every port against "Ports used by Kaspersky Security Center" in the help for
    your version before using the script outside the lab. Supports -WhatIf and -Confirm.

.PARAMETER AgentSubnet
    Remote addresses of managed devices (and distribution points / secondary servers).

.PARAMETER ConsoleSubnet
    Remote addresses of administrator workstations.

.PARAMETER WebConsolePort
    HTTPS port chosen for the KSC Web Console during installation (default 8080).

.PARAMETER FirewallProfile
    Firewall profiles the rules apply to.

.EXAMPLE
    .\Set-KscServerFirewallRule.ps1 -WhatIf

.EXAMPLE
    .\Set-KscServerFirewallRule.ps1 -IncludeOpenApi -IncludeWebConsole -ConsoleSubnet 10.0.100.0/24

.NOTES
    Lab: ksc-lab-01-01-administration-server-install. Validation status: static review.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string[]]$AgentSubnet = @('10.0.10.0/24', '10.0.100.0/24'),
    [string[]]$ConsoleSubnet = @('10.0.100.0/24'),
    [ValidateRange(1, 65535)]
    [int]$WebConsolePort = 8080,
    [ValidateSet('Domain', 'Private', 'Public')]
    [string[]]$FirewallProfile = @('Domain'),
    [switch]$IncludeOpenApi,
    [switch]$IncludeWebConsole,
    [switch]$IncludePackagePublishing,
    [switch]$IncludeLegacyPort
)

#Requires -RunAsAdministrator
$ErrorActionPreference = 'Stop'
$group = 'Kaspersky Security Center'

$rules = [System.Collections.Generic.List[object]]::new()
$rules.Add(@{ Name = 'KSC - Network Agent TLS (TCP 13000)'; Protocol = 'TCP'; Port = 13000; Remote = $AgentSubnet })
$rules.Add(@{ Name = 'KSC - Device shutdown notifications (UDP 13000)'; Protocol = 'UDP'; Port = 13000; Remote = $AgentSubnet })
$rules.Add(@{ Name = 'KSC - Administration Console (TCP 13291)'; Protocol = 'TCP'; Port = 13291; Remote = $ConsoleSubnet })
if ($IncludeOpenApi) {
    $rules.Add(@{ Name = 'KSC - Web Console and Open API (TCP 13299)'; Protocol = 'TCP'; Port = 13299; Remote = $ConsoleSubnet })
}
if ($IncludeWebConsole) {
    $rules.Add(@{ Name = "KSC - Web Console HTTPS (TCP $WebConsolePort)"; Protocol = 'TCP'; Port = $WebConsolePort; Remote = $ConsoleSubnet })
}
if ($IncludePackagePublishing) {
    $rules.Add(@{ Name = 'KSC - Installation package download HTTPS (TCP 8061)'; Protocol = 'TCP'; Port = 8061; Remote = $AgentSubnet })
}
if ($IncludeLegacyPort) {
    Write-Warning 'TCP 14000 carries Network Agent traffic without TLS. Open it only if a legacy agent requires it.'
    $rules.Add(@{ Name = 'KSC - Network Agent without TLS (TCP 14000)'; Protocol = 'TCP'; Port = 14000; Remote = $AgentSubnet })
}

foreach ($r in $rules) {
    $existing = Get-NetFirewallRule -DisplayName $r.Name -ErrorAction SilentlyContinue
    if ($existing) {
        $pf = $existing | Get-NetFirewallPortFilter
        $af = $existing | Get-NetFirewallAddressFilter
        $sameRemote = -not (Compare-Object -ReferenceObject @($af.RemoteAddress) -DifferenceObject @($r.Remote))
        if ($pf.LocalPort -eq [string]$r.Port -and $pf.Protocol -eq $r.Protocol -and $sameRemote -and $existing.Enabled -eq 'True') {
            Write-Verbose "Rule '$($r.Name)' already correct."
            continue
        }
        if ($PSCmdlet.ShouldProcess($r.Name, 'Remove outdated firewall rule')) {
            $existing | Remove-NetFirewallRule
        }
    }
    if ($PSCmdlet.ShouldProcess($r.Name, "Allow inbound $($r.Protocol) $($r.Port) from $($r.Remote -join ',')")) {
        New-NetFirewallRule -DisplayName $r.Name -Group $group -Direction Inbound -Action Allow `
            -Protocol $r.Protocol -LocalPort $r.Port -RemoteAddress $r.Remote -Profile $FirewallProfile | Out-Null
        Write-Output "Created: $($r.Name)"
    }
}

Get-NetFirewallRule -Group $group -ErrorAction SilentlyContinue |
    Select-Object DisplayName, Enabled, Profile,
    @{ n = 'Protocol'; e = { ($_ | Get-NetFirewallPortFilter).Protocol } },
    @{ n = 'LocalPort'; e = { ($_ | Get-NetFirewallPortFilter).LocalPort } },
    @{ n = 'RemoteAddress'; e = { ($_ | Get-NetFirewallAddressFilter).RemoteAddress -join ',' } } |
    Format-Table -AutoSize | Out-String -Width 200 | Write-Output
