<#
.SYNOPSIS
    Network-isolate a Windows host with Windows Defender Firewall, keeping one management/IR address (lab 05-05).
.DESCRIPTION
    Creates high-priority rules that allow traffic only to/from -AllowAddress and blocks everything else in
    both directions on all profiles. The host keeps running so volatile evidence is preserved.
    -Release removes the rules. Supports -WhatIf. Equivalent to EDR "isolate device" in a small lab.
.EXAMPLE
    .\Invoke-LabHostIsolation.ps1 -AllowAddress 10.0.110.50 -WhatIf
    .\Invoke-LabHostIsolation.ps1 -Release
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$AllowAddress = '10.0.110.50',
    [switch]$Release
)
$group = 'LAB-IR-ISOLATION'
if ($Release) {
    if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Remove isolation rules')) {
        Remove-NetFirewallRule -Group $group -ErrorAction SilentlyContinue
        Set-NetFirewallProfile -All -DefaultOutboundAction Allow -DefaultInboundAction Block
        "Isolation released on $env:COMPUTERNAME at $((Get-Date).ToUniversalTime().ToString('o'))"
    }
    return
}
if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, "Isolate (allow only $AllowAddress)")) {
    New-NetFirewallRule -Group $group -DisplayName 'IR allow in from IR workstation' -Direction Inbound -RemoteAddress $AllowAddress -Action Allow | Out-Null
    New-NetFirewallRule -Group $group -DisplayName 'IR allow out to IR workstation' -Direction Outbound -RemoteAddress $AllowAddress -Action Allow | Out-Null
    Set-NetFirewallProfile -All -Enabled True -DefaultInboundAction Block -DefaultOutboundAction Block
    "Isolated $env:COMPUTERNAME at $((Get-Date).ToUniversalTime().ToString('o')); only $AllowAddress allowed"
}
