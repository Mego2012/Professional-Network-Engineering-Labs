<#
.SYNOPSIS
    Restricts the Kaspersky Security Center OpenAPI / Web Console port (TCP 13299) on the
    Administration Server to the Web Console host, and the agent port (TCP 13000) to the lab
    segments that contain agents and secondary servers.

.DESCRIPTION
    Creates or updates rules in the firewall group 'Kaspersky Security Center' (the group used
    by Set-KscServerFirewallRule.ps1 in Lab 01-01). Existing rules with the same display name
    are updated in place, so the script can be run again after a design change.
    Supports -WhatIf / -Confirm. Run elevated on KSC01.

    Setup may also have created its own allow rules for the KSC ports. Those are listed at the
    end (not changed): an unscoped setup rule makes the scoped rule pointless, because Windows
    Firewall allows a connection when any allow rule matches.

.PARAMETER WebConsoleAddress
    Address(es) allowed to reach TCP 13299. Default: WEB01 (10.0.100.25) and the server itself.

.PARAMETER AgentSubnet
    Subnets allowed to reach TCP 13000.

.EXAMPLE
    .\Set-KscOpenApiFirewallScope.ps1 -WhatIf

.NOTES
    Lab: ksc-lab-01-02-web-console-hierarchy-virtual-servers. Validation status: static review.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string[]]$WebConsoleAddress = @('10.0.100.25', '10.0.100.20', '127.0.0.1'),
    [string[]]$AgentSubnet = @('10.0.100.0/24', '10.0.10.0/24', '10.1.100.0/24'),
    [string]$Group = 'Kaspersky Security Center'
)

#Requires -RunAsAdministrator
$ErrorActionPreference = 'Stop'

$rules = @(
    @{ Name = 'KSC - Web Console and OpenAPI (TCP 13299)'; Port = 13299; Remote = $WebConsoleAddress }
    @{ Name = 'KSC - Network Agent TLS (TCP 13000)'; Port = 13000; Remote = $AgentSubnet }
)

foreach ($r in $rules) {
    $existing = Get-NetFirewallRule -DisplayName $r.Name -ErrorAction SilentlyContinue
    if ($existing) {
        if ($PSCmdlet.ShouldProcess($r.Name, "Set remote address scope to $($r.Remote -join ', ')")) {
            $existing | Set-NetFirewallRule -RemoteAddress $r.Remote -Enabled True
        }
    }
    elseif ($PSCmdlet.ShouldProcess($r.Name, "Create rule TCP $($r.Port) from $($r.Remote -join ', ')")) {
        New-NetFirewallRule -DisplayName $r.Name -Direction Inbound -Protocol TCP -LocalPort $r.Port `
            -RemoteAddress $r.Remote -Action Allow -Profile Domain -Group $Group | Out-Null
    }
}

Write-Output 'Other enabled inbound allow rules that open 13000 or 13299 (review their scope):'
Get-NetFirewallRule -Direction Inbound -Enabled True -Action Allow |
    Where-Object { $_.DisplayGroup -ne $Group } |
    ForEach-Object {
        $pf = $_ | Get-NetFirewallPortFilter
        if ($pf.LocalPort -contains '13000' -or $pf.LocalPort -contains '13299') {
            [pscustomobject]@{
                DisplayName = $_.DisplayName
                LocalPort   = ($pf.LocalPort -join ',')
                Remote      = (($_ | Get-NetFirewallAddressFilter).RemoteAddress -join ',')
            }
        }
    }
