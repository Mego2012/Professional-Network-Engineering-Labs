<#
.SYNOPSIS
    Performs a TLS handshake with a service (LDAPS, HTTPS) and validates its certificate chain (read-only).

.DESCRIPTION
    Opens a TCP connection to -HostName:-Port, completes a TLS client handshake with SNI = HostName,
    and reports the negotiated protocol, the server certificate (subject, issuer, SANs, expiry) and
    the result of an X509Chain build with ONLINE revocation checking of the whole chain. A failed
    chain element is listed with its status (for example RevocationStatusUnknown, Revoked,
    PartialChain). The handshake itself accepts any certificate so that broken chains can still be
    inspected; trust is judged by the chain result.

.PARAMETER HostName
    DNS name of the service, for example dc01.corp.example.com.

.PARAMETER Port
    TCP port: 636 (LDAPS), 443 (HTTPS), 3269 (global catalog over TLS). Default: 443.

.EXAMPLE
    .\Test-LabTlsEndpoint.ps1 -HostName dc01.corp.example.com -Port 636

.EXAMPLE
    .\Test-LabTlsEndpoint.ps1 -HostName web.corp.example.com -Port 443

.NOTES
    Lab: win-lab-05-03-02-service-certificates-ldaps-smb-quic. Runs on any Windows PowerShell 5.1+ client.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^[A-Za-z0-9.-]+$')]
    [string]$HostName,

    [Parameter()]
    [ValidateRange(1, 65535)]
    [int]$Port = 443
)

$tcp = $null
$ssl = $null
try {
    $tcp = New-Object -TypeName System.Net.Sockets.TcpClient -ArgumentList $HostName, $Port
    $acceptAll = [System.Net.Security.RemoteCertificateValidationCallback] { $true }
    $ssl = New-Object -TypeName System.Net.Security.SslStream -ArgumentList $tcp.GetStream(), $false, $acceptAll
    $ssl.AuthenticateAsClient($HostName)
    $cert = New-Object -TypeName System.Security.Cryptography.X509Certificates.X509Certificate2 -ArgumentList $ssl.RemoteCertificate

    $chain = New-Object -TypeName System.Security.Cryptography.X509Certificates.X509Chain
    $chain.ChainPolicy.RevocationMode = [System.Security.Cryptography.X509Certificates.X509RevocationMode]::Online
    $chain.ChainPolicy.RevocationFlag = [System.Security.Cryptography.X509Certificates.X509RevocationFlag]::EntireChain
    $chainOk = $chain.Build($cert)

    [pscustomobject]@{
        Endpoint     = "${HostName}:$Port"
        Protocol     = $ssl.SslProtocol
        Subject      = $cert.Subject
        SAN          = ($cert.DnsNameList.Unicode -join ', ')
        Issuer       = $cert.Issuer
        NotAfter     = $cert.NotAfter
        NameMatches  = [bool]($cert.DnsNameList.Unicode -contains $HostName)
        ChainValid   = $chainOk
        ChainProblem = (($chain.ChainElements | ForEach-Object {
                        $element = $_
                        $element.ChainElementStatus | Where-Object Status -NE 'NoError' |
                            ForEach-Object { '{0}: {1}' -f $element.Certificate.Subject, $_.Status }
                    }) -join '; ')
    }
}
catch {
    Write-Error -Message "TLS test to ${HostName}:$Port failed: $($_.Exception.Message)"
}
finally {
    if ($ssl) { $ssl.Dispose() }
    if ($tcp) { $tcp.Dispose() }
}
