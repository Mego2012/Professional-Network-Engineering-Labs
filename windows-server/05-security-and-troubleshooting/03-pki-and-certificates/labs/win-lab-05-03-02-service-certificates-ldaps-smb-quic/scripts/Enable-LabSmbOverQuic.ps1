<#
.SYNOPSIS
    Maps a certificate to SMB over QUIC on a Windows Server 2025 file server and opens UDP 443.

.DESCRIPTION
    Finds the certificate in Cert:\LocalMachine\My whose DNS names include -ServerName (or uses
    -Thumbprint), checks that it is valid, has a private key and the Server Authentication EKU,
    creates the SMB server certificate mapping and an inbound firewall rule for UDP 443, and
    reports the result. SMB over QUIC is available in all Windows Server 2025 editions (earlier
    releases: Azure Edition only). Supports -WhatIf and -Confirm.

.PARAMETER ServerName
    The DNS name clients will use, for example fs01.corp.example.com.

.PARAMETER Thumbprint
    Optional explicit certificate thumbprint.

.EXAMPLE
    .\Enable-LabSmbOverQuic.ps1 -ServerName fs01.corp.example.com -WhatIf

.NOTES
    Lab: win-lab-05-03-02-service-certificates-ldaps-smb-quic. Run elevated on FS01.
    Reference: https://learn.microsoft.com/windows-server/storage/file-server/smb-over-quic
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^[A-Za-z0-9.-]+$')]
    [string]$ServerName,

    [Parameter()]
    [ValidatePattern('^[A-Fa-f0-9]{40}$')]
    [string]$Thumbprint
)

$serverAuth = '1.3.6.1.5.5.7.3.1'
try {
    $cert = if ($Thumbprint) {
        Get-Item -Path "Cert:\LocalMachine\My\$Thumbprint" -ErrorAction Stop
    }
    else {
        Get-ChildItem -Path Cert:\LocalMachine\My |
            Where-Object { $_.DnsNameList.Unicode -contains $ServerName -and $_.NotAfter -gt (Get-Date) } |
            Sort-Object -Property NotAfter -Descending | Select-Object -First 1
    }
    if (-not $cert) { throw "No valid certificate for $ServerName in LocalMachine\My." }
    if (-not $cert.HasPrivateKey) { throw "Certificate $($cert.Thumbprint) has no private key." }
    if ($cert.EnhancedKeyUsageList.ObjectId -notcontains $serverAuth) { throw 'Certificate lacks the Server Authentication EKU.' }

    if ($PSCmdlet.ShouldProcess($ServerName, "Map certificate $($cert.Thumbprint) for SMB over QUIC")) {
        Get-SmbServerCertificateMapping -ErrorAction SilentlyContinue | Where-Object Name -EQ $ServerName |
            Remove-SmbServerCertificateMapping -Force -ErrorAction SilentlyContinue
        New-SmbServerCertificateMapping -Name $ServerName -Thumbprint $cert.Thumbprint -StoreName My -ErrorAction Stop | Out-Null
    }

    if (-not (Get-NetFirewallRule -Name 'LAB-SMB-QUIC-In' -ErrorAction SilentlyContinue) -and
        $PSCmdlet.ShouldProcess('Windows Firewall', 'Allow inbound UDP 443 (SMB over QUIC)')) {
        New-NetFirewallRule -Name 'LAB-SMB-QUIC-In' -DisplayName 'LAB SMB over QUIC (UDP 443)' -Direction Inbound `
            -Protocol UDP -LocalPort 443 -Action Allow -Profile Domain, Private -ErrorAction Stop | Out-Null
    }

    Get-SmbServerCertificateMapping | Select-Object -Property Name, Thumbprint, StoreName, Type
}
catch {
    Write-Error -Message "SMB over QUIC configuration failed: $($_.Exception.Message)"
    exit 1
}
