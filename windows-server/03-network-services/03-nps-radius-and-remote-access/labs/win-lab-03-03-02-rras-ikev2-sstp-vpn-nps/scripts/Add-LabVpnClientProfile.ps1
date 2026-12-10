#Requires -Version 5.1
<#
.SYNOPSIS
    Creates the IKEv2 and SSTP VPN profiles on CL-REMOTE for lab 03-03-02.

.DESCRIPTION
    - Builds a PEAP (inner EAP-MSCHAPv2) EAP configuration with New-EapConfiguration.
    - Adds 'Corp VPN IKEv2' (TunnelType Ikev2) and 'Corp VPN SSTP' (TunnelType Sstp), both split-tunnel
      with a route to 10.0.100.0/24 and encryption required.
    - Applies the IKEv2 IPsec policy that matches the server (AES-256 / SHA-256 / DH14 / PFS2048).
    Credentials are entered interactively by rasdial or the Windows VPN UI - never stored here.
    Server-name validation for PEAP is set afterwards in the profile properties (README Task 5).

.PARAMETER ServerAddress
    Public name of the VPN server (default vpn.corp.example.com, resolved through the hosts file).

.PARAMETER CorpPrefix
    Route pushed into the tunnel (default 10.0.100.0/24).

.EXAMPLE
    .\Add-LabVpnClientProfile.ps1 -WhatIf

.NOTES
    Lab: win-lab-03-03-02-rras-ikev2-sstp-vpn-nps. Static review only - not executed on an emulator.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidatePattern('^[a-z0-9.-]+$')]
    [string]$ServerAddress = 'vpn.corp.example.com',

    [ValidatePattern('^\d{1,3}(\.\d{1,3}){3}/\d{1,2}$')]
    [string]$CorpPrefix = '10.0.100.0/24'
)

$ErrorActionPreference = 'Stop'

$inner = New-EapConfiguration
$peap = New-EapConfiguration -Peap -FastReconnect $true -TunnledEapAuthMethod $inner.EapConfigXmlStream

$profiles = @(
    @{ Name = 'Corp VPN IKEv2'; Tunnel = 'Ikev2' },
    @{ Name = 'Corp VPN SSTP'; Tunnel = 'Sstp' }
)
foreach ($p in $profiles) {
    if (Get-VpnConnection -Name $p.Name -ErrorAction SilentlyContinue) {
        Write-Verbose "$($p.Name) exists - remove it first to recreate."
        continue
    }
    if ($PSCmdlet.ShouldProcess($p.Name, "Add $($p.Tunnel) profile to $ServerAddress")) {
        Add-VpnConnection -Name $p.Name -ServerAddress $ServerAddress -TunnelType $p.Tunnel `
            -AuthenticationMethod Eap -EapConfigXmlStream $peap.EapConfigXmlStream `
            -EncryptionLevel Required -SplitTunneling -Force
        Add-VpnConnectionRoute -ConnectionName $p.Name -DestinationPrefix $CorpPrefix
    }
}

if ($PSCmdlet.ShouldProcess('Corp VPN IKEv2', 'Set IPsec policy AES256/SHA256/Group14/PFS2048')) {
    Set-VpnConnectionIPsecConfiguration -ConnectionName 'Corp VPN IKEv2' -AuthenticationTransformConstants SHA256128 `
        -CipherTransformConstants AES256 -EncryptionMethod AES256 -IntegrityCheckMethod SHA256 `
        -DHGroup Group14 -PfsGroup PFS2048 -Force
}

Get-VpnConnection | Format-Table Name, ServerAddress, TunnelType, SplitTunneling, ConnectionStatus -AutoSize
