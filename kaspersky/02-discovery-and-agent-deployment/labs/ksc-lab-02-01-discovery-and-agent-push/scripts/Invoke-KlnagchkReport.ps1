<#
.SYNOPSIS
    Runs the Kaspersky Network Agent check utility (klnagchk.exe) and turns its text output
    into an object with the values that matter for connectivity troubleshooting.

.DESCRIPTION
    klnagchk prints the connection settings stored in Network Agent (Administration Server
    address, SSL/non-SSL ports, SSL usage, proxy), service state and the result of a
    connection attempt to the Administration Server. Its output is plain text, localized
    to the OS/agent language, and its exact wording differs between versions, so the parser
    uses tolerant English patterns and always returns the raw text as well.
    The script only runs klnagchk without switches (read-only check). Run it elevated.

    Returned properties:
      ServerAddress, SslPort, NonSslPort, UseSsl, UseProxy, ServiceRunning,
      ConnectionSucceeded, ExpectedServerMatches, ExitCode, RawOutput

.PARAMETER KlnagchkPath
    Full path of klnagchk.exe. The default is the usual Network Agent folder on 64-bit
    Windows; it differs between versions and for custom installs.

.PARAMETER ExpectedServer
    Administration Server address the agent should use. A mismatch is reported.

.PARAMETER SavePath
    Optional file to save the raw output for a ticket.

.EXAMPLE
    .\Invoke-KlnagchkReport.ps1 -ExpectedServer KSC01.corp.example.com

.EXAMPLE
    .\Invoke-KlnagchkReport.ps1 -SavePath C:\Temp\klnagchk-CL02.txt | Format-List

.NOTES
    Lab: ksc-lab-02-01-discovery-and-agent-push. Validation status: static review.
    Parsing patterns are based on representative English output; adjust them for your build.
#>
[CmdletBinding()]
param(
    [string]$KlnagchkPath = (Join-Path -Path ${env:ProgramFiles(x86)} -ChildPath 'Kaspersky Lab\NetworkAgent\klnagchk.exe'),
    [string]$ExpectedServer = 'KSC01.corp.example.com',
    [string]$SavePath
)

$ErrorActionPreference = 'Stop'

if (-not (Test-Path -LiteralPath $KlnagchkPath -PathType Leaf)) {
    throw "klnagchk.exe not found at '$KlnagchkPath'. Is Network Agent installed? Pass -KlnagchkPath for a custom folder."
}

$raw = & $KlnagchkPath 2>&1 | ForEach-Object { $_.ToString() }
$exit = $LASTEXITCODE
$text = $raw -join [Environment]::NewLine
if ($SavePath) { Set-Content -LiteralPath $SavePath -Value $text -Encoding UTF8 }

function Get-Match {
    param([string]$Pattern)
    $m = [regex]::Match($text, $Pattern, 'IgnoreCase, Multiline')
    if ($m.Success) { return $m.Groups[1].Value.Trim() }
    return $null
}

$server = Get-Match "Administration Server address:\s*'?([^'\r\n]+)'?"
$sslPort = Get-Match "SSL ports?:\s*'?([0-9, ]+)'?"
$nonSsl = Get-Match "(?<!SSL )ports of the Administration Server:\s*'?([0-9, ]+)'?"
if (-not $nonSsl) { $nonSsl = Get-Match "Administration Server ports:\s*'?([0-9, ]+)'?" }
$useSsl = Get-Match 'Use SSL:\s*(\S+)'
$useProxy = Get-Match 'Use proxy server:\s*(\S+)'

$serviceRunning = [regex]::IsMatch($text, "Network Agent service.*is running", 'IgnoreCase')
$connectionOk = [regex]::IsMatch($text, '(Checking connection|Attempt to connect).*Administration Server.*(OK|successful)', 'IgnoreCase') -and
    -not [regex]::IsMatch($text, '(Checking connection|Attempt to connect).*Administration Server.*(error|failed)', 'IgnoreCase')

$result = [pscustomobject]@{
    ComputerName          = $env:COMPUTERNAME
    ServerAddress         = $server
    SslPort               = $sslPort
    NonSslPort            = $nonSsl
    UseSsl                = $useSsl
    UseProxy              = $useProxy
    ServiceRunning        = $serviceRunning
    ConnectionSucceeded   = $connectionOk
    ExpectedServerMatches = ($server -and $server -ieq $ExpectedServer)
    ExitCode              = $exit
    RawOutput             = $text
}

if (-not $server) {
    Write-Warning 'Could not parse the Administration Server address; read RawOutput (output may be localized).'
}
elseif (-not $result.ExpectedServerMatches) {
    Write-Warning "Agent uses '$server' but '$ExpectedServer' was expected. Reconfigure with klmover or reinstall with a corrected package."
}
if (-not $connectionOk) {
    Write-Warning 'No successful connection to the Administration Server found in the output. Check DNS, TCP 13000 and the server certificate.'
}
$result
