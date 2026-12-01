<#
.SYNOPSIS
    Checks PKI health from a client: CRL freshness over HTTP and chain validation (read-only).

.DESCRIPTION
    Downloads each CRL URL, parses it with certutil -dump to read Next Update and reports the
    remaining days, then validates the computer certificates issued from the given template
    with certutil -verify -urlfetch. Results are emitted as objects and optionally to CSV.

.PARAMETER CrlUrl
    One or more HTTP CRL URLs to check.

.PARAMETER WarningDays
    Days before Next Update at which a CRL is reported as Warning.

.PARAMETER TemplateName
    Display name fragment of the template whose local machine certificates are validated.

.PARAMETER CsvPath
    Optional CSV output path.

.EXAMPLE
    .\Test-LabPkiHealth.ps1 -CrlUrl 'http://pki.corp.example.com/CertEnroll/CORP-ROOT-CA.crl', 'http://pki.corp.example.com/CertEnroll/CORP-ISSUING-CA01.crl'

.NOTES
    Lab: win-lab-05-03-two-tier-pki. Run on SRV01 or any domain member.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^http://.+\.crl$')]
    [string[]]$CrlUrl,

    [Parameter()]
    [ValidateRange(1, 180)]
    [int]$WarningDays = 2,

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$TemplateName = 'CorpComputer',

    [Parameter()]
    [ValidatePattern('\.csv$')]
    [string]$CsvPath
)

$results = [System.Collections.Generic.List[object]]::new()
$tempFile = Join-Path -Path ([System.IO.Path]::GetTempPath()) -ChildPath 'lab-pki-check.crl'

foreach ($url in $CrlUrl) {
    $row = [ordered]@{ Check = 'CRL'; Target = $url; Status = 'Error'; Detail = $null }
    try {
        Invoke-WebRequest -Uri $url -OutFile $tempFile -UseBasicParsing -ErrorAction Stop
        $dump = & certutil.exe -dump $tempFile
        $line = $dump | Select-String -Pattern '^\s*NextUpdate:\s*(.+)$' | Select-Object -First 1
        if ($line) {
            $nextUpdate = [datetime]::Parse($line.Matches[0].Groups[1].Value.Trim())
            $days = [math]::Round(($nextUpdate - (Get-Date)).TotalDays, 1)
            $row.Detail = "NextUpdate $nextUpdate ($days days)"
            if ($days -le 0) { $row.Status = 'Expired' }
            elseif ($days -le $WarningDays) { $row.Status = 'Warning' }
            else { $row.Status = 'OK' }
        }
        else {
            $row.Detail = 'NextUpdate not found in certutil output'
        }
    }
    catch {
        $row.Detail = $_.Exception.Message
    }
    $results.Add([pscustomobject]$row)
}

$certs = Get-ChildItem -Path Cert:\LocalMachine\My | Where-Object -FilterScript {
    $templateExt = $_.Extensions | Where-Object -FilterScript { $_.Oid.Value -eq '1.3.6.1.4.1.311.21.7' } | Select-Object -First 1
    $templateExt -and ($templateExt.Format($false) -match $TemplateName)
}
if (-not $certs) {
    $results.Add([pscustomobject]@{ Check = 'Certificate'; Target = $TemplateName; Status = 'Missing'; Detail = 'No machine certificate from this template; run certutil -pulse' })
}
foreach ($cert in $certs) {
    $cerFile = Join-Path -Path ([System.IO.Path]::GetTempPath()) -ChildPath "$($cert.Thumbprint).cer"
    [System.IO.File]::WriteAllBytes($cerFile, $cert.RawData)
    $verify = & certutil.exe -verify -urlfetch $cerFile
    $ok = ($LASTEXITCODE -eq 0) -and -not ($verify -match 'ERROR|Revocation Status: Unknown')
    $results.Add([pscustomobject]@{
            Check  = 'Certificate'
            Target = "$($cert.Subject) [$($cert.Thumbprint)]"
            Status = $(if ($ok) { 'OK' } else { 'ChainError' })
            Detail = "NotAfter $($cert.NotAfter)"
        })
    Remove-Item -Path $cerFile -Force -ErrorAction SilentlyContinue
}

Remove-Item -Path $tempFile -Force -ErrorAction SilentlyContinue
if ($CsvPath) {
    $results | Export-Csv -Path $CsvPath -NoTypeInformation -Encoding UTF8
}
$results
