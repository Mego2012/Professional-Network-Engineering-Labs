<#
.SYNOPSIS
    Pre-failover readiness test of the DR site (network, ports, DNS, time) from the DR backup server.

.DESCRIPTION
    Used in lab vbr-lab-05-01-hyperv-replication-failover (Task 1 and runbook step "Prerequisites").
    Run on VBRDR01. Read-only. Checks:
      - Reachability of the DR gateway, DR DC/DNS and the DR Hyper-V host.
      - Veeam control ports from VBRDR01 to both Hyper-V hosts (6160, 6162, 6163).
      - Name resolution of the protected servers through the DR DNS server.
      - Clock offset between VBRDR01 and the DR DC (w32tm stripchart, one sample).

.PARAMETER DrGateway
    DR gateway (default 10.1.100.1).

.PARAMETER DrDnsServer
    DR DNS server (default 10.1.100.10).

.PARAMETER HyperVHost
    Hyper-V hosts to test (default hv01 and hv02 in corp.example.com).

.PARAMETER ProtectedName
    Names that must resolve (default app01, fs01).

.EXAMPLE
    .\Test-DrSiteReadiness.ps1 | Format-Table -AutoSize

.NOTES
    Lab: vbr-lab-05-01-hyperv-replication-failover. Validation status: static review.
    Veeam PowerShell reference: https://helpcenter.veeam.com/docs/vbr/powershell/
    Uses only Windows networking cmdlets and w32tm.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$DrGateway = '10.1.100.1',

    [string]$DrDnsServer = '10.1.100.10',

    [string[]]$HyperVHost = @('hv01.corp.example.com', 'hv02.corp.example.com'),

    [string[]]$ProtectedName = @('app01.corp.example.com', 'fs01.corp.example.com')
)

$ErrorActionPreference = 'Stop'

foreach ($ip in $DrGateway, $DrDnsServer) {
    [pscustomobject]@{ Check = 'Ping'; Target = $ip; OK = (Test-Connection -ComputerName $ip -Count 2 -Quiet); Detail = '' }
}

foreach ($h in $HyperVHost) {
    foreach ($p in 6160, 6162, 6163) {
        $t = Test-NetConnection -ComputerName $h -Port $p -WarningAction SilentlyContinue
        [pscustomobject]@{ Check = "TCP $p"; Target = $h; OK = $t.TcpTestSucceeded; Detail = "$($t.RemoteAddress)" }
    }
}

foreach ($n in $ProtectedName) {
    $r = Resolve-DnsName -Name $n -Server $DrDnsServer -Type A -ErrorAction SilentlyContinue
    [pscustomobject]@{ Check = 'DNS'; Target = $n; OK = [bool]$r; Detail = ($r.IPAddress -join ', ') }
}

$offset = w32tm /stripchart /computer:$DrDnsServer /samples:1 /dataonly 2>&1 | Select-Object -Last 1
[pscustomobject]@{ Check = 'Time offset'; Target = $DrDnsServer; OK = ($offset -match '[+-]0+\.\d+s'); Detail = "$offset" }
