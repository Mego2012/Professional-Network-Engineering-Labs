#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Configures EDGE01 (Windows Server RRAS) as the on-premises end of an IKEv2 site-to-site tunnel to Azure.

.DESCRIPTION
    - Installs RemoteAccess with Routing and enables the site-to-site role (Install-RemoteAccess -VpnType VpnS2S).
    - Creates demand-dial interface 'AzureS2S' to the Azure VPN gateway public IP with a pre-shared key that is
      prompted with Read-Host -AsSecureString, the Azure prefixes as routes (metric 100) and a custom IPsec policy
      that matches the policy on the Azure connection (AES256/SHA256/DH14, no PFS, 27000 s).
    - Makes the interface persistent and connects it.
    EDGE01 needs two NICs: 'LAN' (10.0.100.1/24) and 'WAN' (reaches the Internet; UDP 500/4500 forwarded to it).

.EXAMPLE
    .\Set-LabEdgeRras.ps1 -AzureGatewayIp 198.51.100.30 -WhatIf

.NOTES
    Lab: win-lab-06-04-02-rras-s2s-vpn-hybrid-dns. Static review only - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][ipaddress]$AzureGatewayIp,
    [string[]]$AzurePrefixes = @('10.20.0.0/16'),
    [string]$InterfaceName = 'AzureS2S'
)

$ErrorActionPreference = 'Stop'
if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Install RemoteAccess + Routing and enable S2S')) {
    Install-WindowsFeature RemoteAccess, Routing -IncludeManagementTools | Out-Null
    if (-not (Get-RemoteAccess -ErrorAction SilentlyContinue | Where-Object VpnS2SStatus -eq 'Installed')) {
        Install-RemoteAccess -VpnType VpnS2S
    }
}

$psk = Read-Host -AsSecureString -Prompt 'Pre-shared key (identical to the Azure connection cn-hq)'
$plain = [System.Net.NetworkCredential]::new('', $psk).Password
$subnets = $AzurePrefixes | ForEach-Object { "$($_):100" }

if ($PSCmdlet.ShouldProcess($InterfaceName, "Create IKEv2 interface to $AzureGatewayIp")) {
    if (Get-VpnS2SInterface -Name $InterfaceName -ErrorAction SilentlyContinue) {
        Disconnect-VpnS2SInterface -Name $InterfaceName -Force -ErrorAction SilentlyContinue
        Remove-VpnS2SInterface -Name $InterfaceName -Force
    }
    Add-VpnS2SInterface -Name $InterfaceName -Destination $AzureGatewayIp.IPAddressToString -Protocol IKEv2 `
        -AuthenticationMethod PSKOnly -SharedSecret $plain -IPv4Subnet $subnets -Persistent
    Set-VpnS2SInterface -Name $InterfaceName -CustomPolicy -EncryptionMethod AES256 -IntegrityCheckMethod SHA256 `
        -DHGroup Group14 -CipherTransformConstants AES256 -AuthenticationTransformConstants SHA256128 -PfsGroup None `
        -SALifeTimeSeconds 27000 -SADataSizeForRenegotiationKilobytes 102400000
    Connect-VpnS2SInterface -Name $InterfaceName
}
Remove-Variable plain
Start-Sleep -Seconds 15
Get-VpnS2SInterface -Name $InterfaceName | Format-List Name, Destination, ConnectionState, IPv4Subnet, Protocol
Get-NetRoute -DestinationPrefix ($AzurePrefixes) -ErrorAction SilentlyContinue | Format-Table DestinationPrefix, InterfaceAlias, RouteMetric
