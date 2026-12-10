<#
.SYNOPSIS
    Forest-wide replication triage: per-link status from repadmin /showrepl * /csv, DSA options, key events.

.DESCRIPTION
    Implements Task 1 (and re-checks) of lab win-lab-02-04-03-replication-failure-recovery. Read-only.
      Links  : every inbound partner/naming context with last success, failure count, last error and a hint
      Options: DSA options per DC (repadmin /options) - flags DISABLE_INBOUND_REPL / DISABLE_OUTBOUND_REPL
      Events : count of Directory Service events 1988 (lingering object), 2042 (too long since last replication),
               2095 (USN rollback), 2170 (VM generation ID change) and 1925 / 1311 (connectivity/topology) in -Hours
    Error hints: 1722 RPC unavailable (network/firewall), 8524 DNS lookup failure (_msdcs CNAME/A),
    8453 access denied, 8606 / 8614 lingering objects / tombstone lifetime exceeded, 1256 remote system unavailable,
    8456/8457 replication disabled on source/destination.

.PARAMETER Hours
    Event look-back window. Default 24.

.EXAMPLE
    .\Get-LabReplicationReport.ps1 | Format-Table -AutoSize -Wrap

.NOTES
    Lab: win-lab-02-04-03-replication-failure-recovery. Validation status: static review - not executed.
#>
[CmdletBinding()]
param(
    [ValidateRange(1, 720)]
    [int]$Hours = 24
)

$hint = @{ '1722' = 'RPC server unavailable: network, firewall, DC down'; '8524' = 'DNS lookup failure: check <DSA GUID>._msdcs CNAME and A record'
    '8453' = 'Access denied: secure channel / permissions'; '8606' = 'Lingering object referenced'; '8614' = 'Tombstone lifetime exceeded since last replication'
    '1256' = 'Remote system not available'; '8456' = 'Source DC has outbound replication disabled'; '8457' = 'Destination DC has inbound replication disabled'
    '0' = '' }

$csv = & repadmin.exe /showrepl * /csv | ConvertFrom-Csv
foreach ($r in $csv) {
    [pscustomobject]@{
        Section     = 'Link'
        Destination = $r.'Destination DSA'
        Source      = $r.'Source DSA'
        NC          = $r.'Naming Context'
        Failures    = $r.'Number of Failures'
        LastSuccess = $r.'Last Success Time'
        LastError   = $r.'Last Failure Status'
        Hint        = $hint[[string]$r.'Last Failure Status']
    }
}

foreach ($dc in Get-ADDomainController -Filter *) {
    $opt = (& repadmin.exe /options $dc.HostName 2>&1 | Out-String)
    $flags = ([regex]::Matches($opt, 'DISABLE_\w+|IS_GC') | ForEach-Object Value) -join ','
    [pscustomobject]@{ Section = 'Options'; Destination = $dc.Name; Source = ''; NC = ''; Failures = ''; LastSuccess = ''
        LastError = ''; Hint = $flags }

    try {
        $ev = Get-WinEvent -ComputerName $dc.HostName -FilterHashtable @{ LogName = 'Directory Service'; Id = 1988, 2042, 2095, 2170, 1925, 1311
            StartTime = (Get-Date).AddHours(-$Hours) } -ErrorAction Stop
        $summary = ($ev | Group-Object Id | ForEach-Object { "$($_.Name)x$($_.Count)" }) -join ' '
    }
    catch { $summary = 'none (or unreachable)' }
    [pscustomobject]@{ Section = 'Events'; Destination = $dc.Name; Source = ''; NC = ''; Failures = ''; LastSuccess = ''
        LastError = ''; Hint = $summary }
}
