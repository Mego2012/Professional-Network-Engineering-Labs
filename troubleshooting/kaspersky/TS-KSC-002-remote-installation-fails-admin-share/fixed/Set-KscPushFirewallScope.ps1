<#
.SYNOPSIS
    Updates the remote address scope of the KSC push-installation firewall rules stored in a GPO.

.DESCRIPTION
    Fix for TS-KSC-002. Reads every inbound rule in the given GPO whose display name starts with
    the prefix (default "KSC push - "), shows the current RemoteAddress and replaces it with the
    addresses of the current Administration Server(s) and distribution points.
    Uses Get-NetFirewallRule / Set-NetFirewallRule with -PolicyStore '<domain>\<GPO>'.
    Supports -WhatIf / -Confirm. Clients pick up the change at the next Group Policy refresh.

.PARAMETER GpoName
    GPO that holds the client firewall rules.

.PARAMETER RemoteAddress
    New allowed source addresses (Administration Server, distribution points).

.PARAMETER RulePrefix
    Display-name prefix of the rules to update.

.EXAMPLE
    .\Set-KscPushFirewallScope.ps1 -WhatIf

.EXAMPLE
    .\Set-KscPushFirewallScope.ps1 -RemoteAddress 10.0.100.20, 10.1.100.30

.NOTES
    Ticket: TS-KSC-002. Validation status: static review.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$GpoName = 'SEC - KSC Remote Install Prerequisites',
    [Parameter(Mandatory)]
    [string[]]$RemoteAddress,
    [string]$RulePrefix = 'KSC push - '
)

#Requires -Modules NetSecurity, ActiveDirectory
$ErrorActionPreference = 'Stop'

$store = '{0}\{1}' -f (Get-ADDomain).DNSRoot, $GpoName
$rules = Get-NetFirewallRule -PolicyStore $store | Where-Object { $_.DisplayName -like "$RulePrefix*" -and $_.Direction -eq 'Inbound' }
if (-not $rules) { throw "No rules starting with '$RulePrefix' in $store." }

foreach ($r in $rules) {
    $current = ($r | Get-NetFirewallAddressFilter).RemoteAddress -join ','
    if ($PSCmdlet.ShouldProcess("$store :: $($r.DisplayName)", "RemoteAddress $current -> $($RemoteAddress -join ',')")) {
        Set-NetFirewallRule -PolicyStore $store -Name $r.Name -RemoteAddress $RemoteAddress
        Write-Output "Updated $($r.DisplayName): $current -> $($RemoteAddress -join ',')"
    }
}
Write-Output 'Clients apply the change at the next policy refresh (or gpupdate /target:computer /force).'
