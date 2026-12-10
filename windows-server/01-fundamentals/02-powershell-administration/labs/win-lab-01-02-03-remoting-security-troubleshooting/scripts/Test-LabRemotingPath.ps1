<#
.SYNOPSIS
    Layered, read-only diagnosis of a PowerShell remoting path: name -> TCP -> WinRM -> SPN -> Kerberos -> endpoint.

.DESCRIPTION
    Used in every task of lab win-lab-01-02-03-remoting-security-troubleshooting. For one target it checks:
      1 DNS     : Resolve-DnsName (A record, and whether the input was an IP address)
      2 TCP     : Test-NetConnection 5985 / 5986
      3 WinRM   : Test-WSMan (anonymous identify - proves the listener without authentication)
      4 SPN     : setspn -Q HTTP/<fqdn> - must exist exactly once and on the computer account
      5 Kerberos: klist get HTTP/<fqdn> - can the client get a service ticket
      6 Auth    : Test-WSMan -Authentication Kerberos with the current user
      7 CredSSP : Get-WSManCredSSP (client side) - flags a risky configuration
    Output is a table of Layer / Check / Result / Detail. Nothing is changed.

.PARAMETER ComputerName
    Target as typed by the user (name, FQDN or IP).

.EXAMPLE
    .\Test-LabRemotingPath.ps1 -ComputerName srv01.corp.example.com

.NOTES
    Lab: win-lab-01-02-03-remoting-security-troubleshooting. Validation status: static review - not executed.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$ComputerName
)

$rows = [System.Collections.Generic.List[object]]::new()
function Add-Row ([int]$Layer, [string]$Check, [bool]$Result, [string]$Detail) {
    $rows.Add([pscustomobject]@{ Layer = $Layer; Check = $Check; Result = if ($Result) { 'PASS' } else { 'FAIL' }; Detail = $Detail })
}

$isIp = [bool]($ComputerName -as [ipaddress])
$fqdn = $ComputerName
if ($isIp) {
    Add-Row 1 'Name or IP' $false "Target is an IP address: Kerberos needs a name with an SPN, so WinRM falls back to NTLM (TrustedHosts or HTTPS required)"
    $ptr = Resolve-DnsName -Name $ComputerName -Type PTR -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($ptr) { $fqdn = $ptr.NameHost }
}
else {
    $a = Resolve-DnsName -Name $ComputerName -Type A -ErrorAction SilentlyContinue | Where-Object Type -EQ 'A' | Select-Object -First 1
    Add-Row 1 'DNS A record' ([bool]$a) ($(if ($a) { "$($a.Name) -> $($a.IPAddress)" } else { 'no A record' }))
    if ($a) { $fqdn = $a.Name }
}

foreach ($port in 5985, 5986) {
    $t = Test-NetConnection -ComputerName $ComputerName -Port $port -WarningAction SilentlyContinue
    Add-Row 2 "TCP $port" $t.TcpTestSucceeded $t.RemoteAddress
}

try { $null = Test-WSMan -ComputerName $ComputerName -ErrorAction Stop; Add-Row 3 'WinRM identify (anonymous)' $true 'listener answers' }
catch { Add-Row 3 'WinRM identify (anonymous)' $false $_.Exception.Message }

if (-not $isIp -or $fqdn -ne $ComputerName) {
    $spn = "HTTP/$fqdn"
    $q = & setspn.exe -Q $spn 2>&1 | Out-String
    $owners = @([regex]::Matches($q, '(?m)^CN=[^\r\n]+') | ForEach-Object Value)
    $ok = ($owners.Count -eq 0) -or ($owners.Count -eq 1 -and $owners[0] -match '^CN=' + [regex]::Escape($fqdn.Split('.')[0]) + ',')
    $detail = if ($owners.Count -eq 0) { 'no explicit HTTP SPN - KDC maps HTTP to HOST on the computer account (OK)' } else { 'registered on: ' + ($owners -join ' | ') }
    Add-Row 4 "SPN $spn" $ok $detail

    $k = & klist.exe get $spn 2>&1 | Out-String
    Add-Row 5 "Kerberos ticket $spn" ($k -match 'Ticket\s*#\d|#0>') (($k -split "`r?`n" | Where-Object { $_ -match 'Error|Server:|KerbTicket' } | Select-Object -First 2) -join ' ')

    try { $null = Test-WSMan -ComputerName $fqdn -Authentication Kerberos -ErrorAction Stop; Add-Row 6 'WinRM Kerberos auth' $true $fqdn }
    catch { Add-Row 6 'WinRM Kerberos auth' $false (($_.Exception.Message -split "`n")[0]) }
}

$cred = Get-WSManCredSSP | Out-String
$credOn = $cred -notmatch 'not configured to allow delegating'
Add-Row 7 'CredSSP client disabled' (-not $credOn) (($cred -split "`r?`n" | Where-Object { $_ }) -join ' / ')

$rows | Sort-Object Layer | Format-Table -AutoSize -Wrap
