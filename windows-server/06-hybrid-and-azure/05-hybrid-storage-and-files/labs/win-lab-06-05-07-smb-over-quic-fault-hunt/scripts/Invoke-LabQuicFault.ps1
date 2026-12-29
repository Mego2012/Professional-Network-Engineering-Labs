#Requires -RunAsAdministrator
<#
.SYNOPSIS
    ANSWER KEY - injects the faults of win-lab-06-05-07 (SMB over QUIC). Learners must not read this first.
.DESCRIPTION
    Server-side faults (run on SRV-FS01):
      F1 Map fs.corp.example.com to an older certificate (simulates a renewal without re-mapping)
      F2 Block every client certificate issued by CORP-CA (issuer block beats the SHA256 grants)
      F4 Disable SMB over QUIC on the server
    Client-side faults (run on the named laptop):
      F3 Remove the client certificate mapping on CL-REMOTE
      F5 Disable the SMB over QUIC client on CL-REMOTE2 (after it has been "found" and unblocked)
    Supports -WhatIf.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)] [ValidateSet('F1', 'F2', 'F3', 'F4', 'F5')] [string[]] $Fault,
    [string] $QuicName = 'fs.corp.example.com',
    [string] $IssuerName = 'CN=CORP-CA, DC=corp, DC=example, DC=com'
)
$ErrorActionPreference = 'Stop'

foreach ($f in $Fault) {
    switch ($f) {
        'F1' {
            $old = New-SelfSignedCertificate -DnsName $QuicName -CertStoreLocation Cert:\LocalMachine\My `
                -TextExtension @('2.5.29.37={text}1.3.6.1.5.5.7.3.1') -NotBefore (Get-Date).AddDays(-400) -NotAfter (Get-Date).AddDays(-1)
            if ($PSCmdlet.ShouldProcess($QuicName, "Re-map to expired certificate $($old.Thumbprint)")) {
                Remove-SmbServerCertificateMapping -Name $QuicName -Force
                New-SmbServerCertificateMapping -Name $QuicName -Thumbprint $old.Thumbprint -StoreName My -RequireClientAuthentication $true | Out-Null
            }
        }
        'F2' {
            if ($PSCmdlet.ShouldProcess($QuicName, "Block issuer $IssuerName")) {
                Block-SmbClientAccessToServer -Name $QuicName -IdentifierType ISSUER -Identifier $IssuerName -Force
            }
        }
        'F3' {
            if ($PSCmdlet.ShouldProcess($QuicName, 'Remove client certificate mapping')) {
                Get-SmbClientCertificateMapping | Where-Object Namespace -eq $QuicName | Remove-SmbClientCertificateMapping -Force
            }
        }
        'F4' {
            if ($PSCmdlet.ShouldProcess('SMB server', 'EnableSMBQUIC = False')) { Set-SmbServerConfiguration -EnableSMBQUIC $false -Force }
        }
        'F5' {
            if ($PSCmdlet.ShouldProcess('SMB client', 'EnableSMBQUIC = False')) { Set-SmbClientConfiguration -EnableSMBQUIC $false -Force }
        }
    }
    Write-Output "Injected $f on $env:COMPUTERNAME"
}
