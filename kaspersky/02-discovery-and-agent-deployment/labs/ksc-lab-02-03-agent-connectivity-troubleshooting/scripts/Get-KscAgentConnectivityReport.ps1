<#
.SYNOPSIS
    Collects the evidence needed to troubleshoot one Network Agent's connection to the
    Kaspersky Security Center Administration Server, layer by layer.

.DESCRIPTION
    Read-only. Run elevated on the managed device. Checks, in order:
      1. Network Agent service (klnagent) state.
      2. DNS: does the server name resolve, and to which address.
      3. TCP reachability of 13000 (TLS) and 14000 (non-TLS) on the server.
      4. Inbound Windows Firewall rules that allow or block UDP 15000 (management signals).
      5. klnagchk output: configured server address, Use SSL, ports, and the connection result.
    The verdict column names the first failing layer. klnagchk wording differs between versions
    and languages; read RawKlnagchk when the parser finds nothing.

.EXAMPLE
    .\Get-KscAgentConnectivityReport.ps1 | Format-List

.NOTES
    Lab: ksc-lab-02-03-agent-connectivity-troubleshooting. Validation status: static review.
    Ports: KSC 15.1 "Ports used by Kaspersky Security Center" (13000 TCP TLS, 14000 TCP optional,
    15000 UDP on the Network Agent).
#>
[CmdletBinding()]
param(
    [string]$ServerAddress = 'KSC01.corp.example.com',
    [string]$KlnagchkPath = (Join-Path -Path ${env:ProgramFiles(x86)} -ChildPath 'Kaspersky Lab\NetworkAgent\klnagchk.exe')
)

$ErrorActionPreference = 'Stop'

$svc = Get-Service -Name klnagent -ErrorAction SilentlyContinue
$dns = Resolve-DnsName -Name $ServerAddress -Type A -ErrorAction SilentlyContinue | Where-Object Type -EQ 'A' | Select-Object -First 1
$t13000 = Test-NetConnection -ComputerName $ServerAddress -Port 13000 -WarningAction SilentlyContinue
$t14000 = Test-NetConnection -ComputerName $ServerAddress -Port 14000 -WarningAction SilentlyContinue

$udpRules = Get-NetFirewallRule -Direction Inbound -Enabled True | ForEach-Object {
    $pf = $_ | Get-NetFirewallPortFilter
    if ($pf.Protocol -eq 'UDP' -and ($pf.LocalPort -contains '15000')) {
        '{0} ({1})' -f $_.DisplayName, $_.Action
    }
}
$udpBlocked = [bool]($udpRules | Where-Object { $_ -match '\(Block\)$' })

$raw = ''
if (Test-Path -LiteralPath $KlnagchkPath -PathType Leaf) {
    $raw = (& $KlnagchkPath 2>&1 | ForEach-Object { $_.ToString() }) -join [Environment]::NewLine
}
function Get-Value([string]$Pattern) {
    $m = [regex]::Match($raw, $Pattern, 'IgnoreCase, Multiline')
    if ($m.Success) { $m.Groups[1].Value.Trim() } else { $null }
}
$cfgServer = Get-Value "Administration Server address:\s*'?([^'\r\n]+)'?"
$useSsl = Get-Value 'Use SSL:\s*(\S+)'
$connectOk = [regex]::IsMatch($raw, 'connection to Administration Server.*OK', 'IgnoreCase')

$verdict = if (-not $svc -or $svc.Status -ne 'Running') { '1 Service: klnagent not running' }
elseif (-not $dns) { "2 DNS: $ServerAddress does not resolve" }
elseif ($useSsl -eq '0') { '3 Agent configured without TLS (14000) - reconfigure with klmover' }
elseif (-not $t13000.TcpTestSucceeded) { '3 Network: TCP 13000 unreachable (router ACL or server firewall)' }
elseif ($cfgServer -and $cfgServer -ine $ServerAddress) { "5 Agent points to '$cfgServer'" }
elseif (-not $connectOk) { '5 klnagchk: connection not confirmed - check certificate and server logs' }
elseif ($udpBlocked) { '4 Connected, but UDP 15000 blocked: no immediate sync/task start from the server' }
else { 'OK' }

[pscustomobject]@{
    ComputerName     = $env:COMPUTERNAME
    AgentService     = if ($svc) { $svc.Status } else { 'not installed' }
    ServerResolvesTo = if ($dns) { $dns.IPAddress } else { $null }
    Tcp13000         = $t13000.TcpTestSucceeded
    Tcp14000         = $t14000.TcpTestSucceeded
    Udp15000Rules    = ($udpRules -join '; ')
    AgentServer      = $cfgServer
    AgentUseSsl      = $useSsl
    KlnagchkConnect  = $connectOk
    Verdict          = $verdict
    RawKlnagchk      = $raw
}
