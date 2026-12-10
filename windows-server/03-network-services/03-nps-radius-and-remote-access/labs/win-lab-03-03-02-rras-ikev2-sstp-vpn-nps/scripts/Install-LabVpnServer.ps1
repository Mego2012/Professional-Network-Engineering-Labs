#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Configures SRV-VPN01 as an RRAS VPN server (IKEv2 + SSTP) that authenticates through NPS.

.DESCRIPTION
    - Installs DirectAccess-VPN, Routing, IIS (Web-Server, for the public CRL) and management tools.
    - Runs Install-RemoteAccess -VpnType Vpn with a RADIUS server, the RADIUS shared secret
      (read with Read-Host -AsSecureString) and a static IPv4 pool.
    - Binds the SSTP certificate (Set-RemoteAccess -SslCertificate).
    - Applies a custom IKEv2 policy: AES-256 / SHA-256 / DH group 14 / PFS 2048.
    - Disables DNS registration on the External NIC and creates C:\inetpub\wwwroot\CertEnroll.

.PARAMETER RadiusServer
    NPS server address (default 10.0.100.30).

.PARAMETER CertificateThumbprint
    Thumbprint of the CN=vpn.corp.example.com certificate in Cert:\LocalMachine\My.

.PARAMETER PoolStart
    First address of the client pool (default 10.0.100.200).

.PARAMETER PoolEnd
    Last address of the client pool (default 10.0.100.220).

.EXAMPLE
    .\Install-LabVpnServer.ps1 -CertificateThumbprint 0123456789ABCDEF0123456789ABCDEF01234567 -WhatIf

.NOTES
    Lab: win-lab-03-03-02-rras-ikev2-sstp-vpn-nps. Static review only - not executed on an emulator.
    Reference: https://learn.microsoft.com/powershell/module/remoteaccess/install-remoteaccess
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ipaddress]$RadiusServer = '10.0.100.30',

    [Parameter(Mandatory)]
    [ValidatePattern('^[0-9A-Fa-f]{40}$')]
    [string]$CertificateThumbprint,

    [ipaddress]$PoolStart = '10.0.100.200',

    [ipaddress]$PoolEnd = '10.0.100.220'
)

$ErrorActionPreference = 'Stop'

$cert = Get-Item -Path "Cert:\LocalMachine\My\$CertificateThumbprint"
$ekus = $cert.EnhancedKeyUsageList.ObjectId
foreach ($oid in '1.3.6.1.5.5.7.3.1', '1.3.6.1.5.5.8.2.2') {
    if ($ekus -notcontains $oid) { Write-Warning "Certificate lacks EKU $oid - IKEv2 clients will fail with error 13801." }
}

foreach ($feature in 'DirectAccess-VPN', 'Routing', 'Web-Server', 'RSAT-RemoteAccess-PowerShell') {
    if (-not (Get-WindowsFeature -Name $feature).Installed) {
        if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, "Install $feature")) {
            Install-WindowsFeature -Name $feature -IncludeManagementTools | Out-Null
        }
    }
}

if ($PSCmdlet.ShouldProcess('External', 'Do not register the public address in DNS')) {
    Set-DnsClient -InterfaceAlias 'External' -RegisterThisConnectionsAddress $false
}

$installed = $false
try { $installed = ((Get-RemoteAccess).VpnStatus -eq 'Installed') } catch { $installed = $false }
if (-not $installed -and $PSCmdlet.ShouldProcess($env:COMPUTERNAME, "Install VPN, RADIUS $RadiusServer, pool $PoolStart-$PoolEnd")) {
    $secure = Read-Host -AsSecureString -Prompt "RADIUS shared secret for $RadiusServer (same as on NPS)"
    $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
    try {
        Install-RemoteAccess -VpnType Vpn -RadiusServer $RadiusServer.IPAddressToString `
            -SharedSecret ([Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr)) -MsgAuthenticator Enabled `
            -IPAddressRange $PoolStart.IPAddressToString, $PoolEnd.IPAddressToString
    }
    finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr) }
}

if ($PSCmdlet.ShouldProcess('SSTP', "Bind certificate $($cert.Subject)")) {
    Set-RemoteAccess -SslCertificate $cert
}

if ($PSCmdlet.ShouldProcess('IKEv2', 'Custom policy AES256/SHA256/Group14/PFS2048')) {
    Set-VpnServerConfiguration -CustomPolicy -EncryptionMethod AES256 -IntegrityCheckMethod SHA256 `
        -CipherTransformConstants AES256 -AuthenticationTransformConstants SHA256128 `
        -DHGroup Group14 -PfsGroup PFS2048 -SALifeTimeSeconds 28800
}

$crlDir = 'C:\inetpub\wwwroot\CertEnroll'
if (-not (Test-Path -Path $crlDir) -and $PSCmdlet.ShouldProcess($crlDir, 'Create public CRL folder')) {
    New-Item -Path $crlDir -ItemType Directory | Out-Null
    Write-Output "Copy the CA's *.crl files from DC01 to $crlDir after every CRL publication."
}

if ($PSCmdlet.ShouldProcess('RemoteAccess', 'Restart service')) {
    Restart-Service -Name RemoteAccess
}

Get-RemoteAccess | Format-List VpnStatus, SslCertificate
Get-VpnServerConfiguration | Format-List TunnelType, EncryptionMethod, DHGroup, PfsGroup, CustomPolicy
