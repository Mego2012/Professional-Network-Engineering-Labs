<#
.SYNOPSIS
    Copies the Kaspersky Security Center Administration Server certificate (public part only)
    to a folder so that the Web Console installer on another host, or a secondary server
    wizard, can trust it, and prints its thumbprint for comparison.

.DESCRIPTION
    The Administration Server keeps its certificate as klserver.cer under the KSC data folder
    (by default %ProgramData%\KasperskyLab\adminkit\1093\cert on KSC for Windows - verify the
    path for your version). Only the .cer file (no private key) is copied. The thumbprint is
    printed so the administrator can compare it with what the Web Console installer or the
    secondary server wizard shows. Supports -WhatIf.

.PARAMETER CertificatePath
    Path of klserver.cer.

.PARAMETER Destination
    Target folder (local or UNC), for example \\WEB01.corp.example.com\c$\KscCert.

.EXAMPLE
    .\Export-KscServerCertificate.ps1 -Destination '\\WEB01.corp.example.com\c$\KscCert' -WhatIf

.NOTES
    Lab: ksc-lab-01-02-web-console-hierarchy-virtual-servers. Validation status: static review.
    Never copy the private key (klserver.pfx or the key container) off the Administration Server.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$CertificatePath = (Join-Path -Path $env:ProgramData -ChildPath 'KasperskyLab\adminkit\1093\cert\klserver.cer'),
    [Parameter(Mandatory)]
    [string]$Destination
)

$ErrorActionPreference = 'Stop'

if (-not (Test-Path -LiteralPath $CertificatePath -PathType Leaf)) {
    throw "Certificate not found at '$CertificatePath'. Check the KSC data folder for your version."
}

$cert = [System.Security.Cryptography.X509Certificates.X509Certificate2]::new($CertificatePath)
[pscustomobject]@{
    Subject    = $cert.Subject
    Issuer     = $cert.Issuer
    NotBefore  = $cert.NotBefore
    NotAfter   = $cert.NotAfter
    Thumbprint = $cert.Thumbprint
    DnsNames   = ($cert.DnsNameList | ForEach-Object Unicode) -join ', '
}

if ($cert.NotAfter -lt (Get-Date).AddDays(30)) {
    Write-Warning 'The certificate expires within 30 days; plan its renewal before relying on it.'
}

if ($PSCmdlet.ShouldProcess($Destination, 'Copy klserver.cer (public certificate only)')) {
    if (-not (Test-Path -LiteralPath $Destination)) { New-Item -Path $Destination -ItemType Directory | Out-Null }
    Copy-Item -LiteralPath $CertificatePath -Destination (Join-Path -Path $Destination -ChildPath 'klserver.cer') -Force
    Write-Output "Copied to $Destination"
}
