#Requires -Version 5.1
#Requires -Modules DhcpServer
<#
.SYNOPSIS
    Read-only health check of a DHCP failover pair: state, pool split, time offset and configuration drift.

.DESCRIPTION
    Compares the local server with its partner for one relationship:
      - failover state and mode on both sides;
      - free addresses on this server versus the partner (Get-DhcpServerv4ScopeStatistics -Failover);
      - clock offset to the partner (w32tm /stripchart), which must stay below 60 seconds;
      - reservations and scope option values on both partners.

.PARAMETER PartnerServer
    FQDN of the failover partner.

.PARAMETER Relationship
    Failover relationship name (default DHCP01-DHCP02).

.PARAMETER ScopeId
    Scope to compare (default 10.0.10.0).

.EXAMPLE
    .\Get-DhcpFailoverHealth.ps1 -PartnerServer srv-dhcp02.corp.example.com

.NOTES
    Lab: win-lab-03-02-03-dhcp-failover-recovery-rogue. Static review only - not executed on an emulator.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^[a-z0-9.-]+$')]
    [string]$PartnerServer,

    [string]$Relationship = 'DHCP01-DHCP02',

    [ipaddress]$ScopeId = '10.0.10.0'
)

function New-Result {
    param([string]$Check, [bool]$Ok, [string]$Detail)
    [pscustomobject]@{ Check = $Check; Result = $(if ($Ok) { 'Pass' } else { 'Fail' }); Detail = $Detail }
}

$local = Get-DhcpServerv4Failover -Name $Relationship -ErrorAction SilentlyContinue
$remote = Get-DhcpServerv4Failover -Name $Relationship -ComputerName $PartnerServer -ErrorAction SilentlyContinue
New-Result 'Failover state' ($local.State -eq 'Normal' -and $remote.State -eq 'Normal') "$($local.State) / $($remote.State)"
New-Result 'Mode and MCLT match' ($local.Mode -eq $remote.Mode -and $local.MaxClientLeadTime -eq $remote.MaxClientLeadTime) `
    "$($local.Mode) $($local.MaxClientLeadTime) / $($remote.Mode) $($remote.MaxClientLeadTime)"

$stats = Get-DhcpServerv4ScopeStatistics -ScopeId $ScopeId -Failover -ErrorAction SilentlyContinue
if ($stats) {
    New-Result 'Free addresses (this / partner)' ($stats.AddressesFreeOnThisServer -gt 0) `
        "$($stats.AddressesFreeOnThisServer) / $($stats.AddressesFreeOnPartnerServer)"
}

$chart = & w32tm.exe /stripchart /computer:$PartnerServer /samples:1 /dataonly 2>&1 | Out-String
if ($chart -match '([+-]\d+\.\d+)s') {
    $offset = [double]$Matches[1]
    New-Result 'Time offset to partner' ([math]::Abs($offset) -lt 60) ('{0:+0.0000;-0.0000}s' -f $offset)
}
else { New-Result 'Time offset to partner' $false 'w32tm could not measure the partner' }

$resLocal = @(Get-DhcpServerv4Reservation -ScopeId $ScopeId | ForEach-Object { "$($_.IPAddress)|$($_.ClientId)" })
$resRemote = @(Get-DhcpServerv4Reservation -ScopeId $ScopeId -ComputerName $PartnerServer | ForEach-Object { "$($_.IPAddress)|$($_.ClientId)" })
$diff = Compare-Object -ReferenceObject $resLocal -DifferenceObject $resRemote
$detail = if ($diff) {
    ($diff | ForEach-Object { '{0} {1}' -f $(if ($_.SideIndicator -eq '<=') { "only on $env:COMPUTERNAME" } else { "only on $PartnerServer" }), $_.InputObject }) -join '; '
}
else { "$($resLocal.Count) reservation(s)" }
New-Result 'Reservations identical' (-not $diff) $detail

$optLocal = @(Get-DhcpServerv4OptionValue -ScopeId $ScopeId | ForEach-Object { "$($_.OptionId)=$($_.Value -join ',')" })
$optRemote = @(Get-DhcpServerv4OptionValue -ScopeId $ScopeId -ComputerName $PartnerServer | ForEach-Object { "$($_.OptionId)=$($_.Value -join ',')" })
$optDiff = Compare-Object -ReferenceObject $optLocal -DifferenceObject $optRemote
New-Result 'Scope options identical' (-not $optDiff) ($(if ($optDiff) { ($optDiff.InputObject -join '; ') } else { $optLocal -join ' ' }))
