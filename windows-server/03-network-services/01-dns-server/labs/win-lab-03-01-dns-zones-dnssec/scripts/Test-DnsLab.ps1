#Requires -Version 5.1
<#
.SYNOPSIS
    Verifies the objectives of lab win-lab-03-01-dns-zones-dnssec.

.DESCRIPTION
    Read-only checks using Resolve-DnsName against the primary and secondary
    servers. Returns one object per check (Check, Result, Detail) so the output
    can be piped to Format-Table or Export-Csv.

.PARAMETER DnsServer
    Primary DNS server (DC01).

.PARAMETER SecondaryServer
    Secondary DNS server (SRV-DNS01).

.PARAMETER ZoneName
    AD-integrated zone. Default corp.example.com.

.EXAMPLE
    .\Test-DnsLab.ps1 -DnsServer 10.0.100.10 -SecondaryServer 10.0.100.12 | Format-Table -AutoSize

.NOTES
    Makes no changes; SupportsShouldProcess is declared for consistency with the lab tooling.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][ipaddress]$DnsServer,
    [Parameter(Mandatory)][ipaddress]$SecondaryServer,
    [ValidatePattern('^[a-z0-9.-]+$')][string]$ZoneName = 'corp.example.com'
)

function New-CheckResult {
    param([string]$Check, [bool]$Passed, [string]$Detail)
    [pscustomobject]@{ Check = $Check; Result = $(if ($Passed) { 'Pass' } else { 'Fail' }); Detail = $Detail }
}

$p = $DnsServer.IPAddressToString
$s = $SecondaryServer.IPAddressToString

$a = Resolve-DnsName -Name "intranet.$ZoneName" -Type A -Server $p -DnsOnly -ErrorAction SilentlyContinue |
    Where-Object Type -eq 'A'
New-CheckResult "$ZoneName A record" ([bool]$a) ("intranet -> {0}" -f ($a.IPAddress -join ','))

$c = Resolve-DnsName -Name "www.$ZoneName" -Type CNAME -Server $p -DnsOnly -ErrorAction SilentlyContinue |
    Where-Object Type -eq 'CNAME'
New-CheckResult 'CNAME www' ($c.NameHost -eq "intranet.$ZoneName") ("www -> {0}" -f $c.NameHost)

$ptr = Resolve-DnsName -Name $s -Type PTR -Server $p -DnsOnly -ErrorAction SilentlyContinue
New-CheckResult "Reverse lookup $s" ([bool]$ptr) ($ptr.NameHost -join ',')

$cf = Resolve-DnsName -Name 'app.partner.example.org' -Type A -Server $p -DnsOnly -ErrorAction SilentlyContinue
New-CheckResult 'Conditional forwarder' ([bool]$cf) ("app.partner.example.org -> {0}" -f ($cf.IPAddress -join ','))

$soaP = Resolve-DnsName -Name 'lab.example.net' -Type SOA -Server $p -DnsOnly -ErrorAction SilentlyContinue |
    Where-Object Type -eq 'SOA'
$soaS = Resolve-DnsName -Name 'lab.example.net' -Type SOA -Server $s -DnsOnly -ErrorAction SilentlyContinue |
    Where-Object Type -eq 'SOA'
New-CheckResult 'SOA serial lab.example.net' ($soaP -and $soaS -and $soaP.SerialNumber -eq $soaS.SerialNumber) `
    ("primary {0} / secondary {1}" -f $soaP.SerialNumber, $soaS.SerialNumber)

$keys = Resolve-DnsName -Name $ZoneName -Type DNSKEY -Server $p -DnssecOk -ErrorAction SilentlyContinue |
    Where-Object { $_.QueryType -eq 'DNSKEY' }
New-CheckResult 'DNSSEC DNSKEY present' (@($keys).Count -ge 2) ("{0} DNSKEY records" -f @($keys).Count)
