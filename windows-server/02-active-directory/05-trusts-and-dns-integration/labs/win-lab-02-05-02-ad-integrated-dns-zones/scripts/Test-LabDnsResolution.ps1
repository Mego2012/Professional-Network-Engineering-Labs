<#
.SYNOPSIS
    Read-only resolution test for lab win-lab-02-05-02-ad-integrated-dns-zones.

.DESCRIPTION
    Queries every lab name against every CORP DNS server (and SRV01 for its own zones) with Resolve-DnsName
    -DnsOnly -NoHostsFile and returns one object per query with the answer or the error. Run on CL01 (or any
    machine on LAB-SW). Makes no changes, so it has no -WhatIf.

.PARAMETER DnsServer
    DNS servers to query. Default DC01 and DC02.

.EXAMPLE
    .\Test-LabDnsResolution.ps1 | Format-Table -AutoSize

.EXAMPLE
    .\Test-LabDnsResolution.ps1 | Where-Object Result -ne 'OK'

.NOTES
    Lab: win-lab-02-05-02-ad-integrated-dns-zones. Validation status: static review - not executed.
#>
[CmdletBinding()]
param(
    [string[]]$DnsServer = @('10.0.100.10', '10.0.100.11')
)

$tests = @(
    @{ Name = 'intranet.corp.example.com'; Type = 'A' },
    @{ Name = 'files.corp.example.com'; Type = 'CNAME' },
    @{ Name = 'lab-owner.corp.example.com'; Type = 'TXT' },
    @{ Name = '20.100.0.10.in-addr.arpa'; Type = 'PTR' },
    @{ Name = 'monitor.infra.corp.example.com'; Type = 'A' },
    @{ Name = 'apps.corp.example.com'; Type = 'NS' },
    @{ Name = 'portal.apps.corp.example.com'; Type = 'A' },
    @{ Name = 'www.apps.corp.example.com'; Type = 'CNAME' },
    @{ Name = 'www.partner.example.org'; Type = 'A' },
    @{ Name = 'partner.example.org'; Type = 'MX' },
    @{ Name = '_ldap._tcp.dc._msdcs.corp.example.com'; Type = 'SRV' }
)

foreach ($server in $DnsServer) {
    foreach ($t in $tests) {
        try {
            $answer = Resolve-DnsName -Name $t.Name -Type $t.Type -Server $server -DnsOnly -NoHostsFile -QuickTimeout -ErrorAction Stop |
                Where-Object Section -eq 'Answer'
            $text = ($answer | ForEach-Object {
                    switch ($_.Type) {
                        'A' { $_.IPAddress }
                        'CNAME' { $_.NameHost }
                        'PTR' { $_.NameHost }
                        'NS' { $_.NameHost }
                        'MX' { "$($_.Preference) $($_.NameExchange)" }
                        'SRV' { "$($_.NameTarget):$($_.Port)" }
                        'TXT' { $_.Strings -join ' ' }
                        default { $_.Type }
                    }
                }) -join ', '
            $result = if ($answer) { 'OK' } else { 'NoAnswer' }
        }
        catch {
            $result = 'Error'
            $text = $_.Exception.Message
        }
        [pscustomobject]@{
            Server = $server
            Name   = $t.Name
            Type   = $t.Type
            Result = $result
            Answer = $text
        }
    }
}
