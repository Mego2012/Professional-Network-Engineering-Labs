<#
.SYNOPSIS
    Verifies certificates with certutil -verify -urlfetch and summarises every CDP/AIA problem (read-only).

.DESCRIPTION
    For each certificate (a .cer/.crt file, or a thumbprint in Cert:\LocalMachine\My) the script
    runs "certutil -verify -urlfetch", keeps the raw output in -OutputDirectory, and returns:
      - the overall result (chain verified, revocation check passed or failed),
      - every URL that certutil reports with an error ("Error retrieving URL", 404, expired CRL),
      - lines that mention revoked or untrusted certificates.
    The urlfetch option bypasses the local URL cache, so the report reflects what a client that has
    never seen the CRL/AIA would get. Nothing is changed.

.PARAMETER Path
    Certificate files to verify.

.PARAMETER Thumbprint
    Thumbprints of certificates in Cert:\LocalMachine\My (exported to a temporary file).

.PARAMETER OutputDirectory
    Folder for the raw certutil output. Default: C:\LabPki\verify.

.EXAMPLE
    .\Test-LabCertificateChain.ps1 -Thumbprint 3F2A0000000000000000000000000000000000C9

.EXAMPLE
    .\Test-LabCertificateChain.ps1 -Path C:\LabPki\web.cer, C:\LabPki\issuing-ca.cer

.NOTES
    Lab: win-lab-05-03-03-pki-outage-recovery. Runs on any domain member (SRV01, CL01).
#>
[CmdletBinding(DefaultParameterSetName = 'File')]
param(
    [Parameter(Mandatory, ParameterSetName = 'File')]
    [ValidateScript({ Test-Path -Path $_ -PathType Leaf })]
    [string[]]$Path,

    [Parameter(Mandatory, ParameterSetName = 'Store')]
    [ValidatePattern('^[A-Fa-f0-9]{40}$')]
    [string[]]$Thumbprint,

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$OutputDirectory = 'C:\LabPki\verify'
)

New-Item -Path $OutputDirectory -ItemType Directory -Force | Out-Null
if ($PSCmdlet.ParameterSetName -eq 'Store') {
    $Path = foreach ($t in $Thumbprint) {
        $file = Join-Path -Path $OutputDirectory -ChildPath "$t.cer"
        Export-Certificate -Cert "Cert:\LocalMachine\My\$t" -FilePath $file -Force | Out-Null
        $file
    }
}

foreach ($file in $Path) {
    $raw = & certutil.exe -verify -urlfetch $file 2>&1
    $rawFile = Join-Path -Path $OutputDirectory -ChildPath ('{0}-{1:yyyyMMdd-HHmmss}.txt' -f [IO.Path]::GetFileNameWithoutExtension($file), (Get-Date))
    $raw | Set-Content -Path $rawFile -Encoding UTF8

    $problems = $raw | Where-Object {
        $_ -match 'Error retrieving URL|ERROR_FILE_NOT_FOUND|404|CRYPT_E_REVOCATION_OFFLINE|CRYPT_E_REVOKED|CERT_E_|Expired|Untrusted|revoked'
    } | ForEach-Object { $_.Trim() } | Select-Object -Unique

    [pscustomobject]@{
        Certificate     = Split-Path -Path $file -Leaf
        ChainVerified   = [bool]($raw -match 'Verified Issuance Policies|Verified Application Policies')
        RevocationCheck = if ($raw -match 'Leaf certificate revocation check passed') { 'Passed' } elseif ($raw -match 'revocation') { 'Failed or incomplete' } else { 'Unknown' }
        ExitCode        = $LASTEXITCODE
        Problems        = $problems -join ' | '
        RawOutput       = $rawFile
    }
}
