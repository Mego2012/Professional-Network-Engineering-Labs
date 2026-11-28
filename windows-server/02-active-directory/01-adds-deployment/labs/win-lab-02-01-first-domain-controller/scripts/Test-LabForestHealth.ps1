<#
.SYNOPSIS
    Read-only health report for the lab forest (DCs, DNS locator records, replication, SYSVOL).

.DESCRIPTION
    Verification script for lab win-lab-02-01-first-domain-controller (also reused in
    later AD labs). Run on any DC or on a host with RSAT AD tools. Reports:
      * Forest/domain functional levels and FSMO holders
      * Every DC with site, GC/RODC flags and its DNS client configuration
        (flags DCs that use non-AD resolvers)
      * SRV records for _ldap._tcp.dc._msdcs.<domain>
      * Replication failures (Get-ADReplicationFailure) and repadmin /replsummary
      * SYSVOL/NETLOGON shares on each DC
    Nothing is modified.

.PARAMETER DomainName
    AD domain to check.

.EXAMPLE
    .\Test-LabForestHealth.ps1

.EXAMPLE
    .\Test-LabForestHealth.ps1 -Verbose

.NOTES
    Lab: win-lab-02-01-first-domain-controller. Validation status: static review.
#>
[CmdletBinding()]
param(
    [ValidatePattern('^([a-z0-9-]+\.)+[a-z]{2,}$')]
    [string]$DomainName = 'corp.example.com'
)

#Requires -Modules ActiveDirectory
$ErrorActionPreference = 'Stop'

$forest = Get-ADForest -Identity $DomainName
$domain = Get-ADDomain -Identity $DomainName
Write-Output '=== Forest / domain ==='
[pscustomobject]@{
    Forest         = $forest.Name
    ForestMode     = $forest.ForestMode
    DomainMode     = $domain.DomainMode
    SchemaMaster   = $forest.SchemaMaster
    DomainNaming   = $forest.DomainNamingMaster
    PDCEmulator    = $domain.PDCEmulator
    RIDMaster      = $domain.RIDMaster
    Infrastructure = $domain.InfrastructureMaster
} | Format-List | Out-String | Write-Output

Write-Output '=== Domain controllers ==='
$dcs = Get-ADDomainController -Filter * -Server $DomainName
$dcReport = foreach ($dc in $dcs) {
    $dns = try {
        Invoke-Command -ComputerName $dc.HostName -ErrorAction Stop -ScriptBlock {
            (Get-DnsClientServerAddress -AddressFamily IPv4 | Where-Object { $_.ServerAddresses }).ServerAddresses
        }
    }
    catch { @('unreachable') }
    $bad = $dns | Where-Object { $_ -notlike '10.*' -and $_ -ne '127.0.0.1' }
    [pscustomobject]@{
        Name      = $dc.Name
        IPv4      = $dc.IPv4Address
        Site      = $dc.Site
        GC        = $dc.IsGlobalCatalog
        RODC      = $dc.IsReadOnly
        OS        = $dc.OperatingSystem
        DnsClient = ($dns -join ',')
        DnsOK     = -not $bad
    }
}
$dcReport | Format-Table -AutoSize | Out-String | Write-Output

Write-Output '=== DC locator SRV records ==='
Resolve-DnsName -Name "_ldap._tcp.dc._msdcs.$DomainName" -Type SRV -DnsOnly |
    Where-Object Type -eq 'SRV' | Select-Object NameTarget, Port, Priority, Weight |
    Format-Table -AutoSize | Out-String | Write-Output

Write-Output '=== Replication ==='
$failures = Get-ADReplicationFailure -Scope Domain -Target $DomainName -ErrorAction SilentlyContinue |
    Where-Object FailureCount -gt 0
if ($failures) {
    $failures | Select-Object Server, Partner, FailureCount, LastError, FirstFailureTime | Format-Table -AutoSize |
        Out-String | Write-Output
}
else {
    Write-Output 'No replication failures reported.'
}
& repadmin.exe /replsummary | Write-Output

Write-Output '=== SYSVOL / NETLOGON ==='
foreach ($dc in $dcs) {
    $shares = Get-CimInstance -ClassName Win32_Share -ComputerName $dc.HostName -Filter "Name='SYSVOL' OR Name='NETLOGON'" -ErrorAction SilentlyContinue
    [pscustomobject]@{ DC = $dc.Name; Shares = ($shares.Name -join ','); OK = (@($shares).Count -eq 2) }
}
