#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Prepares SRV-NPS01 for the VPN lab: RADIUS client SRV-VPN01, VPN groups and a configuration backup.

.DESCRIPTION
    - Adds SRV-VPN01 as a RADIUS client; the shared secret is entered twice with
      Read-Host -AsSecureString and must be at least 22 characters.
    - Creates the global groups VPN-Staff and VPN-Contractors (used as network policy conditions).
    - Exports the NPS configuration to -BackupPath before the network policies are edited.
    Network policies themselves are created in the NPS console (README Task 2).

.PARAMETER VpnServerAddress
    Internal address of SRV-VPN01 (default 10.0.100.31) - the source of its RADIUS packets.

.PARAMETER GroupOU
    OU for the groups (default OU=Groups,DC=corp,DC=example,DC=com).

.PARAMETER BackupPath
    NPS export file (default C:\NPS\nps-before-vpn.xml).

.EXAMPLE
    .\Add-LabVpnRadiusClient.ps1 -WhatIf

.NOTES
    Lab: win-lab-03-03-02-rras-ikev2-sstp-vpn-nps. Static review only - not executed on an emulator.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ipaddress]$VpnServerAddress = '10.0.100.31',
    [ValidateNotNullOrEmpty()]
    [string]$GroupOU = 'OU=Groups,DC=corp,DC=example,DC=com',
    [string]$BackupPath = 'C:\NPS\nps-before-vpn.xml'
)

$ErrorActionPreference = 'Stop'
Import-Module NPS
Import-Module ActiveDirectory

function ConvertFrom-LabSecureString {
    param([Parameter(Mandatory)][securestring]$SecureString)
    $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($SecureString)
    try { [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr) }
    finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr) }
}

if ($PSCmdlet.ShouldProcess($BackupPath, 'Export NPS configuration')) {
    New-Item -Path (Split-Path -Path $BackupPath -Parent) -ItemType Directory -Force | Out-Null
    Export-NpsConfiguration -Path $BackupPath
}

if (Get-NpsRadiusClient | Where-Object Name -eq 'SRV-VPN01') {
    Write-Verbose 'RADIUS client SRV-VPN01 exists; use Set-NpsRadiusClient to change it.'
}
elseif ($PSCmdlet.ShouldProcess('SRV-VPN01', "Add RADIUS client $VpnServerAddress")) {
    $first = ConvertFrom-LabSecureString -SecureString (Read-Host -AsSecureString -Prompt 'Shared secret for SRV-VPN01')
    $second = ConvertFrom-LabSecureString -SecureString (Read-Host -AsSecureString -Prompt 'Confirm shared secret')
    if ($first -ne $second) { throw 'Shared secrets do not match.' }
    if ($first.Length -lt 22) { throw 'Use a random shared secret of at least 22 characters.' }
    New-NpsRadiusClient -Name 'SRV-VPN01' -Address $VpnServerAddress.IPAddressToString -SharedSecret $first | Out-Null
    $first = $null; $second = $null
}

foreach ($group in 'VPN-Staff', 'VPN-Contractors') {
    if (-not (Get-ADGroup -Filter "Name -eq '$group'")) {
        if ($PSCmdlet.ShouldProcess($group, "Create global security group in $GroupOU")) {
            New-ADGroup -Name $group -GroupScope Global -GroupCategory Security -Path $GroupOU `
                -Description 'NPS VPN network policy condition (lab 03-03-02)'
        }
    }
}

Get-NpsRadiusClient | Format-Table Name, Address, Enabled -AutoSize
