<#
.SYNOPSIS
    Reproduces TS-WIN-006: disables dynamic DNS updates and enables aggressive scavenging.

.DESCRIPTION
    Lab-only fault injection on an AD-integrated DNS server. Sets DynamicUpdate to None
    on the domain zone and the _msdcs zone, shortens aging intervals to 1 hour, and
    starts scavenging. To make the effect visible quickly in the lab, the DC locator
    records can also be deleted directly with -RemoveDcRecords, which is what
    scavenging would eventually do.

.PARAMETER Zone
    Zones to break.

.PARAMETER RemoveDcRecords
    Also delete the _ldap/_kerberos SRV records immediately.

.EXAMPLE
    .\Set-LabDnsUpdateFault.ps1 -WhatIf

.NOTES
    Requires the DnsServer module on a DNS server/DC. Isolated lab only.
    Static review; not executed on a lab host.
#>
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param(
    [string[]]$Zone = @('corp.example.com', '_msdcs.corp.example.com'),
    [switch]$RemoveDcRecords
)

$oneHour = New-TimeSpan -Hours 1
foreach ($z in $Zone) {
    if ($PSCmdlet.ShouldProcess($z, 'DynamicUpdate None, aging 1 h / 1 h')) {
        Set-DnsServerPrimaryZone -Name $z -DynamicUpdate None
        Set-DnsServerZoneAging -Name $z -Aging $true -NoRefreshInterval $oneHour -RefreshInterval $oneHour
    }
}

if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Enable scavenging every hour')) {
    Set-DnsServerScavenging -ScavengingState $true -ScavengingInterval $oneHour -ApplyOnAllZones
}

if ($RemoveDcRecords) {
    $targets = @(
        @{ ZoneName = '_msdcs.corp.example.com'; Name = '_ldap._tcp.dc' },
        @{ ZoneName = '_msdcs.corp.example.com'; Name = '_kerberos._tcp.dc' },
        @{ ZoneName = 'corp.example.com'; Name = '_ldap._tcp' },
        @{ ZoneName = 'corp.example.com'; Name = '_kerberos._tcp' }
    )
    foreach ($t in $targets) {
        if ($PSCmdlet.ShouldProcess("$($t.Name).$($t.ZoneName)", 'Remove SRV records')) {
            Remove-DnsServerResourceRecord -ZoneName $t.ZoneName -Name $t.Name -RRType Srv -Force
        }
    }
}
