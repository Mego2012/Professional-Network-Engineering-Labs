<#
.SYNOPSIS
    Enables DNS aging on AD-integrated zones and scavenging on a single DNS server.

.DESCRIPTION
    Implements Task 5 of lab win-lab-02-05-forest-trust-dns. Run on DC01 as a Domain Admin.
      * Sets aging (no-refresh + refresh intervals) on the listed zones.
      * Enables scavenging on ONE server only (-ScavengingServer), so the server that
        deletes stale records is known; other DNS servers keep scavenging off.
      * Optionally restricts which servers may scavenge each zone (ScavengeServers).
      * Shows the stale candidates: dynamic records older than no-refresh + refresh.
    Static records (no timestamp) are never scavenged.

.PARAMETER ZoneName
    AD-integrated zones to age.

.PARAMETER NoRefreshDays
    No-refresh interval in days.

.PARAMETER RefreshDays
    Refresh interval in days.

.PARAMETER ScavengingServer
    The one DNS server that runs scavenging.

.PARAMETER ScavengingServerIP
    IP address of that server, written to each zone's ScavengeServers list.

.EXAMPLE
    .\Set-LabDnsScavenging.ps1 -WhatIf

.NOTES
    Lab: win-lab-02-05-forest-trust-dns. Validation status: static review.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateNotNullOrEmpty()]
    [string[]]$ZoneName = @('corp.example.com'),

    [ValidateRange(1, 365)]
    [int]$NoRefreshDays = 7,

    [ValidateRange(1, 365)]
    [int]$RefreshDays = 7,

    [ValidateNotNullOrEmpty()]
    [string]$ScavengingServer = 'DC01',

    [ValidateScript({ [System.Net.IPAddress]::TryParse($_, [ref]$null) })]
    [string]$ScavengingServerIP = '10.0.100.10'
)

#Requires -Modules DnsServer
$ErrorActionPreference = 'Stop'

$noRefresh = New-TimeSpan -Days $NoRefreshDays
$refresh = New-TimeSpan -Days $RefreshDays

foreach ($z in $ZoneName) {
    $zone = Get-DnsServerZone -Name $z -ComputerName $ScavengingServer
    if (-not $zone.IsDsIntegrated) { Write-Warning "$z is not AD-integrated." }
    if ($PSCmdlet.ShouldProcess($z, "Aging on: no-refresh $NoRefreshDays d, refresh $RefreshDays d, scavenger $ScavengingServerIP")) {
        Set-DnsServerZoneAging -Name $z -ComputerName $ScavengingServer -Aging $true `
            -NoRefreshInterval $noRefresh -RefreshInterval $refresh -ScavengeServers $ScavengingServerIP
    }
}

if ($PSCmdlet.ShouldProcess($ScavengingServer, 'Enable server scavenging every 7 days')) {
    Set-DnsServerScavenging -ComputerName $ScavengingServer -ScavengingState $true -ScavengingInterval (New-TimeSpan -Days 7) `
        -NoRefreshInterval $noRefresh -RefreshInterval $refresh
}

$cutoff = (Get-Date).Add(-($noRefresh + $refresh))
foreach ($z in $ZoneName) {
    Get-DnsServerZoneAging -Name $z -ComputerName $ScavengingServer |
        Select-Object ZoneName, AgingEnabled, NoRefreshInterval, RefreshInterval, ScavengeServers
    Get-DnsServerResourceRecord -ZoneName $z -ComputerName $ScavengingServer -RRType A |
        Where-Object { $_.Timestamp -and $_.Timestamp -lt $cutoff } |
        Select-Object HostName, Timestamp, @{ Name = 'IPv4'; Expression = { $_.RecordData.IPv4Address } }
}
Get-DnsServerScavenging -ComputerName $ScavengingServer | Select-Object ScavengingState, ScavengingInterval, LastScavengeTime
