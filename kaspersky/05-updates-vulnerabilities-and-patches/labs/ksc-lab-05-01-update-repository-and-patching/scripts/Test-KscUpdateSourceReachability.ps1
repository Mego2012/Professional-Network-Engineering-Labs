<#
.SYNOPSIS
    Tests whether the Administration Server can reach its update sources directly or through
    a proxy - the first check when "Download updates to the Administration Server repository"
    fails.

.DESCRIPTION
    Read-only. For each update URL the script reports:
      * DNS resolution (through the server's configured DNS servers)
      * TCP connection to port 443 (direct)
      * An HTTPS HEAD/GET request, direct or through -ProxyUri (optionally with proxy
        credentials from Get-Credential), and the HTTP status or error
    It also prints the WinHTTP proxy configuration of the host for comparison. KSC uses the
    proxy configured in Administration Server properties (Internet access settings), not
    necessarily the WinHTTP or user proxy - compare both with what this script shows.

    The default URL is an example of a Kaspersky update server host name. Kaspersky
    publishes the list of update and KSN hosts that firewalls/proxies must allow; verify the
    current list on support.kaspersky.com and pass it with -Uri.

.PARAMETER Uri
    Update source URLs to test.

.PARAMETER ProxyUri
    Proxy to test, for example http://proxy.corp.example.com:3128.

.PARAMETER ProxyUseCredential
    Prompt for proxy credentials (Get-Credential).

.EXAMPLE
    .\Test-KscUpdateSourceReachability.ps1

.EXAMPLE
    .\Test-KscUpdateSourceReachability.ps1 -ProxyUri http://proxy.corp.example.com:3128 -ProxyUseCredential

.NOTES
    Lab: ksc-lab-05-01-update-repository-and-patching. Validation status: static review.
#>
[CmdletBinding()]
param(
    [uri[]]$Uri = @('https://dnl-01.geo.kaspersky.com/'),
    [uri]$ProxyUri,
    [switch]$ProxyUseCredential,
    [ValidateRange(2, 120)]
    [int]$TimeoutSec = 15
)

$ErrorActionPreference = 'Stop'
$proxyCred = $null
if ($ProxyUri -and $ProxyUseCredential) {
    $proxyCred = Get-Credential -Message "Credentials for proxy $ProxyUri"
}

Write-Output '=== WinHTTP proxy (system context) ==='
netsh.exe winhttp show proxy | Where-Object { $_.Trim() } | Write-Output

$report = foreach ($u in $Uri) {
    $row = [ordered]@{ Uri = $u.AbsoluteUri; Dns = ''; Tcp443Direct = $false; Https = ''; Path = 'direct' }
    try {
        $row.Dns = ((Resolve-DnsName -Name $u.Host -Type A -ErrorAction Stop | Where-Object Type -EQ 'A').IPAddress |
                Select-Object -First 2) -join ','
    }
    catch { $row.Dns = "FAILED: $($_.Exception.Message)" }

    $client = [System.Net.Sockets.TcpClient]::new()
    try { $row.Tcp443Direct = $client.ConnectAsync($u.Host, 443).Wait(3000) -and $client.Connected }
    catch { $row.Tcp443Direct = $false }
    finally { $client.Dispose() }

    $params = @{ Uri = $u; Method = 'Head'; TimeoutSec = $TimeoutSec; UseBasicParsing = $true; MaximumRedirection = 2 }
    if ($ProxyUri) {
        $params.Proxy = $ProxyUri
        $row.Path = "proxy $ProxyUri"
        if ($proxyCred) { $params.ProxyCredential = $proxyCred }
    }
    try {
        $resp = Invoke-WebRequest @params
        $row.Https = "HTTP $([int]$resp.StatusCode)"
    }
    catch {
        $status = $_.Exception.Response.StatusCode
        $row.Https = if ($status) { "HTTP $([int]$status) $status" } else { "ERROR: $($_.Exception.Message)" }
    }
    [pscustomobject]$row
}

Write-Output ''
$report | Format-Table -AutoSize -Wrap | Out-String -Width 220 | Write-Output

foreach ($r in $report) {
    if ($r.Dns -like 'FAILED*') {
        Write-Warning "$($r.Uri): DNS failed - check DNS forwarders on the domain DNS servers or the proxy (proxy resolves names when used)."
    }
    elseif ($r.Https -like 'ERROR*' -and -not $ProxyUri -and -not $r.Tcp443Direct) {
        Write-Warning "$($r.Uri): no direct path on 443. If the network requires a proxy, configure it in KSC Administration Server properties and re-test with -ProxyUri."
    }
    elseif ($r.Https -match 'HTTP 407') {
        Write-Warning "$($r.Uri): proxy requires authentication (407). Set proxy credentials in KSC Internet access settings."
    }
}
