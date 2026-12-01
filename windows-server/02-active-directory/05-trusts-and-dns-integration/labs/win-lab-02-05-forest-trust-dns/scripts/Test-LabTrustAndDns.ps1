<#
.SYNOPSIS
    Read-only verification of cross-forest DNS resolution, DC locator records and the forest trust.

.DESCRIPTION
    Verification script for lab win-lab-02-05-forest-trust-dns. Run on DC01 (CORP).
      * For every DNS server on a DC in the local domain: does it hold the conditional
        forwarder, and does it resolve the partner's _ldap._tcp.dc._msdcs SRV record?
      * Local DC locator records (domain, site-specific, GC, PDC, Kerberos).
      * Trust properties (Get-ADTrust) and a secure-channel check (nltest /sc_verify).
      * TCP reachability of the partner DC on the ports a forest trust needs.

.PARAMETER PartnerForest
    Partner forest root DNS name.

.PARAMETER PartnerDC
    A partner DC FQDN for port tests.

.PARAMETER LocalDomain
    Local domain DNS name.

.PARAMETER SiteName
    Local AD site for the site-specific SRV query.

.EXAMPLE
    .\Test-LabTrustAndDns.ps1

.NOTES
    Lab: win-lab-02-05-forest-trust-dns. Validation status: static review.
#>
[CmdletBinding()]
param(
    [ValidatePattern('^([a-z0-9-]+\.)+[a-z]{2,}$')]
    [string]$PartnerForest = 'lab.example.net',

    [ValidateNotNullOrEmpty()]
    [string]$PartnerDC = 'labdc01.lab.example.net',

    [ValidatePattern('^([a-z0-9-]+\.)+[a-z]{2,}$')]
    [string]$LocalDomain = 'corp.example.com',

    [ValidateNotNullOrEmpty()]
    [string]$SiteName = 'Default-First-Site-Name'
)

#Requires -Modules ActiveDirectory, DnsServer
$ErrorActionPreference = 'Stop'

Write-Output '=== Conditional forwarder on each DNS DC ==='
$dnsDcs = Get-ADDomainController -Filter * -Server $LocalDomain
$fwd = foreach ($dc in $dnsDcs) {
    $zone = Get-DnsServerZone -Name $PartnerForest -ComputerName $dc.HostName -ErrorAction SilentlyContinue
    $srv = Resolve-DnsName -Name "_ldap._tcp.dc._msdcs.$PartnerForest" -Type SRV -Server $dc.IPv4Address -DnsOnly -ErrorAction SilentlyContinue |
        Where-Object Type -eq 'SRV'
    [pscustomobject]@{
        DnsServer  = $dc.Name
        ZoneType   = $zone.ZoneType
        DsIntegr   = $zone.IsDsIntegrated
        Masters    = ($zone.MasterServers.IPAddressToString -join ',')
        PartnerSRV = ($srv.NameTarget -join ',')
        OK         = [bool]$srv
    }
}
$fwd | Format-Table -AutoSize | Out-String | Write-Output

Write-Output '=== Local DC locator records ==='
$names = @(
    "_ldap._tcp.dc._msdcs.$LocalDomain", "_ldap._tcp.$SiteName._sites.dc._msdcs.$LocalDomain",
    "_ldap._tcp.gc._msdcs.$LocalDomain", "_ldap._tcp.pdc._msdcs.$LocalDomain", "_kerberos._tcp.$LocalDomain"
)
$loc = foreach ($n in $names) {
    $r = Resolve-DnsName -Name $n -Type SRV -DnsOnly -ErrorAction SilentlyContinue | Where-Object Type -eq 'SRV'
    [pscustomobject]@{ Record = $n; Targets = ($r.NameTarget -join ','); OK = [bool]$r }
}
$loc | Format-Table -AutoSize | Out-String | Write-Output

Write-Output '=== Trust ==='
Get-ADTrust -Filter "Target -eq '$PartnerForest'" |
    Select-Object Target, Direction, ForestTransitive, SelectiveAuthentication, SIDFilteringForestAware, SIDFilteringQuarantined |
    Format-List | Out-String | Write-Output
& nltest.exe "/sc_verify:$PartnerForest"

Write-Output '=== Ports to partner DC ==='
foreach ($p in 53, 88, 135, 389, 445, 464, 3268) {
    $t = Test-NetConnection -ComputerName $PartnerDC -Port $p -WarningAction SilentlyContinue
    [pscustomobject]@{ Port = $p; Open = $t.TcpTestSucceeded }
}
