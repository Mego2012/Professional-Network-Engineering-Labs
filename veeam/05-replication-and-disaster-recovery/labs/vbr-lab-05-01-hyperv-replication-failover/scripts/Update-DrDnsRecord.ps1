<#
.SYNOPSIS
    DR runbook step: points DNS A records of failed-over servers to their DR addresses (or back).

.DESCRIPTION
    Implements Task 7 of lab vbr-lab-05-01-hyperv-replication-failover and the fix in ticket TS-VBR-005.
    Run on a DNS server of corp.example.com (DC04 at the DR site). For each server in -Map the script:
      1. Reads the current A record.
      2. Replaces its address with the DR address (-Direction Failover) or the HQ address
         (-Direction Failback), with a short TTL so clients pick up the change quickly.
      3. Prints the old and new values. -WhatIf shows the change without making it.
    Guests normally re-register in DNS after re-IP; this script removes the dependency on that
    and on stale records with long TTLs.

.PARAMETER ZoneName
    DNS zone (default corp.example.com).

.PARAMETER Map
    Hashtable: host name -> @(HQ address, DR address).

.PARAMETER Direction
    Failover (use DR addresses) or Failback (use HQ addresses).

.PARAMETER TtlSeconds
    TTL written on the record (default 300).

.EXAMPLE
    .\Update-DrDnsRecord.ps1 -Direction Failover -WhatIf

.EXAMPLE
    .\Update-DrDnsRecord.ps1 -Direction Failback

.NOTES
    Lab: vbr-lab-05-01-hyperv-replication-failover. Validation status: static review.
    Veeam PowerShell reference: https://helpcenter.veeam.com/docs/vbr/powershell/
    Uses the DnsServer module only (no Veeam cmdlets).
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
param(
    [string]$ZoneName = 'corp.example.com',

    [hashtable]$Map = @{
        app01 = @('10.0.100.51', '10.1.100.51')
        fs01  = @('10.0.100.52', '10.1.100.52')
    },

    [Parameter(Mandatory)]
    [ValidateSet('Failover', 'Failback')]
    [string]$Direction,

    [ValidateRange(30, 86400)]
    [int]$TtlSeconds = 300
)

$ErrorActionPreference = 'Stop'
Import-Module DnsServer

$index = if ($Direction -eq 'Failover') { 1 } else { 0 }
foreach ($name in $Map.Keys) {
    $target = $Map[$name][$index]
    $old = Get-DnsServerResourceRecord -ZoneName $ZoneName -Name $name -RRType A -ErrorAction SilentlyContinue |
        Select-Object -First 1
    if (-not $old) {
        if ($PSCmdlet.ShouldProcess("$name.$ZoneName", "Create A $target")) {
            Add-DnsServerResourceRecordA -ZoneName $ZoneName -Name $name -IPv4Address $target `
                -TimeToLive ([timespan]::FromSeconds($TtlSeconds))
        }
        $oldIp = '(none)'
    }
    else {
        $oldIp = $old.RecordData.IPv4Address.IPAddressToString
        if ($oldIp -ne $target -and $PSCmdlet.ShouldProcess("$name.$ZoneName", "Change A $oldIp -> $target")) {
            $new = $old.Clone()
            $new.RecordData.IPv4Address = [System.Net.IPAddress]::Parse($target)
            $new.TimeToLive = [timespan]::FromSeconds($TtlSeconds)
            Set-DnsServerResourceRecord -ZoneName $ZoneName -OldInputObject $old -NewInputObject $new
        }
    }
    [pscustomobject]@{ Host = "$name.$ZoneName"; Old = $oldIp; New = $target; Direction = $Direction }
}
