#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Hardens the SMB server on SRV-FS02 and publishes it with SMB over QUIC (Windows Server 2025, lab 04-01-02).

.DESCRIPTION
    1. SMB settings: SMB1 removed, signing required, AES-256/128-GCM ciphers preferred, unencrypted access rejected
       on encrypted shares.
    2. Certificate for -QuicName: issued by your CA (-Thumbprint) or, for the lab only, a self-signed certificate with
       Server Authentication EKU; its public part is exported to C:\Lab\smb-quic.cer for the clients' Root store.
    3. New-SmbServerCertificateMapping binds the certificate to the name; SMB over QUIC is enabled.
    4. Inbound firewall rule for UDP 443 (Domain, Private, Public).
    Honours -WhatIf.

.PARAMETER QuicName
    DNS name clients use (default fs.corp.example.com).

.PARAMETER Thumbprint
    Thumbprint of an existing certificate in Cert:\LocalMachine\My; omit to create a self-signed lab certificate.

.EXAMPLE
    .\Enable-LabSmbOverQuic.ps1 -WhatIf

.NOTES
    Lab: win-lab-04-01-02-disks-fsrm-classification-smb-quic. Static review only - not executed on an emulator.
    Production: use a certificate from a CA the clients already trust and consider client access control
    (Set-SmbServerCertificateMapping -RequireClientAuthentication, Grant-SmbClientAccessToServer).
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$QuicName = 'fs.corp.example.com',
    [string]$Thumbprint
)

$ErrorActionPreference = 'Stop'

# 1. SMB server hardening ----------------------------------------------------------------
if ($PSCmdlet.ShouldProcess('SMB1', 'Remove feature FS-SMB1')) {
    Uninstall-WindowsFeature -Name FS-SMB1 -ErrorAction SilentlyContinue | Out-Null
}
if ($PSCmdlet.ShouldProcess('SMB server configuration', 'Require signing, GCM ciphers, reject unencrypted access')) {
    Set-SmbServerConfiguration -EnableSMB1Protocol $false -RequireSecuritySignature $true `
        -EncryptionCiphers 'AES_256_GCM, AES_128_GCM' -RejectUnencryptedAccess $true -Force
}

# 2. Certificate -------------------------------------------------------------------------
if (-not $Thumbprint) {
    if ($PSCmdlet.ShouldProcess($QuicName, 'Create self-signed lab certificate')) {
        $cert = New-SelfSignedCertificate -DnsName $QuicName -CertStoreLocation 'Cert:\LocalMachine\My' `
            -KeyAlgorithm ECDSA_nistP256 -TextExtension @('2.5.29.37={text}1.3.6.1.5.5.7.3.1') -NotAfter (Get-Date).AddMonths(6)
        $Thumbprint = $cert.Thumbprint
        New-Item -Path 'C:\Lab' -ItemType Directory -Force | Out-Null
        Export-Certificate -Cert $cert -FilePath 'C:\Lab\smb-quic.cer' | Out-Null
    }
}

# 3. Mapping -----------------------------------------------------------------------------
if ($Thumbprint -and -not (Get-SmbServerCertificateMapping -Name $QuicName -ErrorAction SilentlyContinue) -and
    $PSCmdlet.ShouldProcess($QuicName, "Map certificate $Thumbprint")) {
    New-SmbServerCertificateMapping -Name $QuicName -Thumbprint $Thumbprint -StoreName My | Out-Null
}
if ($PSCmdlet.ShouldProcess('SMB server', 'Enable SMB over QUIC')) {
    Set-SmbServerConfiguration -EnableSMBQUIC $true -Force
}

# 4. Firewall ----------------------------------------------------------------------------
if (-not (Get-NetFirewallRule -DisplayName 'LAB SMB over QUIC (UDP 443)' -ErrorAction SilentlyContinue) -and
    $PSCmdlet.ShouldProcess('UDP 443', 'Create inbound firewall rule')) {
    New-NetFirewallRule -DisplayName 'LAB SMB over QUIC (UDP 443)' -Direction Inbound -Action Allow -Protocol UDP -LocalPort 443 `
        -Profile Domain, Private, Public | Out-Null
}

Get-SmbServerCertificateMapping | Format-Table Name, Thumbprint, Type, Flags -AutoSize
Get-SmbServerConfiguration | Format-List EnableSMB1Protocol, RequireSecuritySignature, EncryptionCiphers, RejectUnencryptedAccess, EnableSMBQUIC
