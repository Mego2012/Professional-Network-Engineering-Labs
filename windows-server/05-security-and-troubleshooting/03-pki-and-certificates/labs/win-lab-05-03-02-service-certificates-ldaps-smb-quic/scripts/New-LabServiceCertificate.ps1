<#
.SYNOPSIS
    Requests a machine certificate with Subject Alternative Names from the enterprise issuing CA.

.DESCRIPTION
    Builds a certreq INF (machine key set, exportable = FALSE, RSA 2048 or ECDSA P-256, SAN
    extension with every DNS name in -DnsName), then runs certreq -new, certreq -submit against
    the issuing CA and certreq -accept so the certificate lands in Cert:\LocalMachine\My with its
    private key. The template must allow "Supply in the request" and the computer must have Enroll
    permission. Returns the installed certificate. Supports -WhatIf and -Confirm.

.PARAMETER DnsName
    DNS names for the certificate. The first one becomes the subject CN.

.PARAMETER Template
    Certificate template (template name, not display name). Default: CorpWebServer.

.PARAMETER CAConfig
    CA configuration string "<CA host>\<CA name>". Default: ca-iss01.corp.example.com\CORP-ISSUING-CA01.

.PARAMETER KeyAlgorithm
    RSA (2048 bit, default) or ECDSA_P256.

.PARAMETER WorkingDirectory
    Folder for the INF, request and response files. Default: C:\LabCerts.

.EXAMPLE
    .\New-LabServiceCertificate.ps1 -DnsName fs01.corp.example.com, files.corp.example.com -WhatIf

.NOTES
    Lab: win-lab-05-03-02-service-certificates-ldaps-smb-quic. Run elevated on the server that will use
    the certificate (FS01, SRV01). certreq.exe is built into Windows.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^[A-Za-z0-9.-]+$')]
    [string[]]$DnsName,

    [Parameter()]
    [ValidatePattern('^[A-Za-z0-9_-]+$')]
    [string]$Template = 'CorpWebServer',

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$CAConfig = 'ca-iss01.corp.example.com\CORP-ISSUING-CA01',

    [Parameter()]
    [ValidateSet('RSA', 'ECDSA_P256')]
    [string]$KeyAlgorithm = 'RSA',

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$WorkingDirectory = 'C:\LabCerts'
)

$base = Join-Path -Path $WorkingDirectory -ChildPath ($DnsName[0] -replace '[^A-Za-z0-9-]', '_')
$keyLines = if ($KeyAlgorithm -eq 'RSA') { "KeyAlgorithm = RSA`r`nKeyLength = 2048`r`nKeyUsage = 0xA0" } else { "KeyAlgorithm = ECDSA_P256`r`nKeyLength = 256`r`nKeyUsage = 0x80" }
$san = ($DnsName | ForEach-Object { "_continue_ = `"dns=$_&`"" }) -join "`r`n"
$inf = @"
[Version]
Signature = "`$Windows NT`$"

[NewRequest]
Subject = "CN=$($DnsName[0])"
MachineKeySet = TRUE
Exportable = FALSE
$keyLines
KeySpec = 0
ProviderName = "Microsoft Software Key Storage Provider"
RequestType = PKCS10
HashAlgorithm = SHA256

[Extensions]
2.5.29.17 = "{text}"
$san

[RequestAttributes]
CertificateTemplate = $Template
"@

try {
    if (-not $PSCmdlet.ShouldProcess(($DnsName -join ', '), "Request certificate from $CAConfig with template $Template")) { return }
    New-Item -Path $WorkingDirectory -ItemType Directory -Force | Out-Null
    Set-Content -Path "$base.inf" -Value $inf -Encoding ASCII

    & certreq.exe -f -q -new "$base.inf" "$base.req" | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "certreq -new failed ($LASTEXITCODE)" }
    & certreq.exe -f -q -submit -config $CAConfig "$base.req" "$base.cer" | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "certreq -submit failed ($LASTEXITCODE); check template permissions and 'Supply in the request'" }
    & certreq.exe -q -accept "$base.cer" | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "certreq -accept failed ($LASTEXITCODE)" }

    $issued = New-Object -TypeName System.Security.Cryptography.X509Certificates.X509Certificate2 -ArgumentList "$base.cer"
    Get-Item -Path "Cert:\LocalMachine\My\$($issued.Thumbprint)" |
        Select-Object -Property Thumbprint, Subject, NotAfter, HasPrivateKey, @{ n = 'SAN'; e = { $_.DnsNameList.Unicode -join ', ' } }
}
catch {
    Write-Error -Message "Certificate request failed: $($_.Exception.Message)"
    exit 1
}
