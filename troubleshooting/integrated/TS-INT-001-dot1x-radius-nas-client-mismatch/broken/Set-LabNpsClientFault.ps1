<#
.SYNOPSIS
    Reproduces TS-INT-001 on NPS01: RADIUS client entry with the wrong address and a different shared secret.

.DESCRIPTION
    Lab-only fault injection. Creates (or overwrites) the RADIUS client "ASW1" on NPS01
    with the address of the switch it replaced (10.0.99.12) instead of ASW1's real
    source address (10.0.99.11). The shared secret is read interactively; for the
    second stage of the lab, type a value that differs from the key configured on
    ASW1. No secret is stored in this script.

.PARAMETER ClientName
    Friendly name of the RADIUS client.

.PARAMETER WrongAddress
    Address of the old switch (the fault).

.EXAMPLE
    .\Set-LabNpsClientFault.ps1 -WhatIf

.NOTES
    Run on NPS01 (NPS module). Isolated lab only. Static review; not executed.
#>
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param(
    [string]$ClientName = 'ASW1',
    [string]$WrongAddress = '10.0.99.12'
)

$secure = Read-Host -Prompt 'Shared secret for the NPS client (lab: use a value DIFFERENT from the switch)' -AsSecureString
$plain = [System.Net.NetworkCredential]::new('', $secure).Password

if ($PSCmdlet.ShouldProcess("NPS client $ClientName", "Set address $WrongAddress and new shared secret")) {
    if (Get-NpsRadiusClient | Where-Object Name -eq $ClientName) {
        Set-NpsRadiusClient -Name $ClientName -Address $WrongAddress -SharedSecret $plain | Out-Null
    }
    else {
        New-NpsRadiusClient -Name $ClientName -Address $WrongAddress -SharedSecret $plain -VendorName 'Cisco' | Out-Null
    }
}
Remove-Variable -Name plain
Get-NpsRadiusClient | Select-Object Name, Address, Enabled, VendorName
