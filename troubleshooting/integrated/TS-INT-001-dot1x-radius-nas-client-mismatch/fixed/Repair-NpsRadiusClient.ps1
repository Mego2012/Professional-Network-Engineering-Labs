<#
.SYNOPSIS
    Corrects TS-INT-001 on NPS01: RADIUS client address and shared secret for ASW1.

.DESCRIPTION
    Sets the RADIUS client "ASW1" to the switch's real RADIUS source address
    (ip radius source-interface Vlan99 = 10.0.99.11) and re-enters the shared secret,
    which must be identical to the key on ASW1. The secret is read with
    Read-Host -AsSecureString (taken from the password vault by the operator) and is
    never written to disk. Then exports the NPS configuration for backup.

.PARAMETER ClientName
    Friendly name of the RADIUS client.

.PARAMETER Address
    Correct RADIUS source address of the switch.

.PARAMETER ExportPath
    Where to export the NPS configuration (contains secrets in encrypted form;
    store securely, never in Git).

.EXAMPLE
    .\Repair-NpsRadiusClient.ps1 -WhatIf

.NOTES
    Run on NPS01 as an administrator. Static review; not executed on a lab host.
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [string]$ClientName = 'ASW1',
    [string]$Address = '10.0.99.11',
    [string]$ExportPath = 'D:\Backup\NPS\nps-config.xml'
)

$secure = Read-Host -Prompt "Shared secret for $ClientName (must equal the switch key)" -AsSecureString
$plain = [System.Net.NetworkCredential]::new('', $secure).Password

if ($PSCmdlet.ShouldProcess("NPS client $ClientName", "Set address $Address and shared secret")) {
    Set-NpsRadiusClient -Name $ClientName -Address $Address -SharedSecret $plain | Out-Null
}
Remove-Variable -Name plain

if ($PSCmdlet.ShouldProcess($ExportPath, 'Export NPS configuration')) {
    Export-NpsConfiguration -Path $ExportPath
}

Get-NpsRadiusClient | Where-Object Name -eq $ClientName | Select-Object Name, Address, Enabled
