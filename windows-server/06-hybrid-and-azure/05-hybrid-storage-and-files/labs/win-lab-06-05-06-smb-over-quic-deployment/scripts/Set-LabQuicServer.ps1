#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Configures SRV-FS01 for SMB over QUIC and (optionally) the KDC proxy - win-lab-06-05-06.
.DESCRIPTION
    1. Requests a certificate from the enterprise CA template "SMBoverQUIC" (Server Authentication EKU) for -QuicName.
    2. Maps it with New-SmbServerCertificateMapping and makes sure SMB over QUIC is enabled.
    3. Opens UDP 443 inbound.
    4. With -EnableKdcProxy: URL ACL, TLS binding of the same certificate on TCP 443, KPSSVC settings, service start,
       TCP 443 firewall rule.
    Supports -WhatIf.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string] $QuicName = 'fs.corp.example.com',
    [string] $Template = 'SMBoverQUIC',
    [switch] $EnableKdcProxy
)
$ErrorActionPreference = 'Stop'

$cert = Get-ChildItem Cert:\LocalMachine\My |
    Where-Object { $_.DnsNameList.Unicode -contains $QuicName -and $_.NotAfter -gt (Get-Date) } | Select-Object -First 1
if (-not $cert -and $PSCmdlet.ShouldProcess($QuicName, "Enroll certificate from template $Template")) {
    $req = Get-Certificate -Template $Template -DnsName $QuicName, "$env:COMPUTERNAME.corp.example.com" `
        -SubjectName "CN=$QuicName" -CertStoreLocation Cert:\LocalMachine\My
    $cert = $req.Certificate
}

if ($cert) {
    if (-not (Get-SmbServerCertificateMapping -Name $QuicName -ErrorAction SilentlyContinue) -and
        $PSCmdlet.ShouldProcess($QuicName, "Map certificate $($cert.Thumbprint)")) {
        New-SmbServerCertificateMapping -Name $QuicName -Thumbprint $cert.Thumbprint -StoreName My | Out-Null
    }
}

if ($PSCmdlet.ShouldProcess('SMB server', 'EnableSMBQUIC = True; firewall UDP 443')) {
    Set-SmbServerConfiguration -EnableSMBQUIC $true -Force
    if (-not (Get-NetFirewallRule -DisplayName 'LAB SMB over QUIC (UDP 443)' -ErrorAction SilentlyContinue)) {
        New-NetFirewallRule -DisplayName 'LAB SMB over QUIC (UDP 443)' -Direction Inbound -Protocol UDP -LocalPort 443 -Action Allow | Out-Null
    }
}

if ($EnableKdcProxy -and $cert -and $PSCmdlet.ShouldProcess('KPSSVC', 'Configure KDC proxy on https://+:443/KdcProxy')) {
    netsh http add urlacl url=https://+:443/KdcProxy user="NT AUTHORITY\Network Service" | Out-Null
    $appId = '{' + [guid]::NewGuid().ToString() + '}'
    netsh http add sslcert ipport=0.0.0.0:443 certhash=$($cert.Thumbprint) appid=$appId | Out-Null
    $key = 'HKLM:\SYSTEM\CurrentControlSet\Services\KPSSVC\Settings'
    New-Item $key -Force | Out-Null
    New-ItemProperty $key -Name HttpsClientAuth -PropertyType DWord -Value 0 -Force | Out-Null
    New-ItemProperty $key -Name DisallowUnprotectedPasswordAuth -PropertyType DWord -Value 0 -Force | Out-Null
    Set-Service kpssvc -StartupType Automatic
    Start-Service kpssvc
    if (-not (Get-NetFirewallRule -DisplayName 'LAB KDC proxy (TCP 443)' -ErrorAction SilentlyContinue)) {
        New-NetFirewallRule -DisplayName 'LAB KDC proxy (TCP 443)' -Direction Inbound -Protocol TCP -LocalPort 443 -Action Allow | Out-Null
    }
}

Get-SmbServerCertificateMapping | Select-Object Name, Thumbprint, StoreName, Flags
