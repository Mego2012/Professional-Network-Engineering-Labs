#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Builds the healthy DNS baseline for lab 03-01-03 on one server role.

.DESCRIPTION
    -Role EdgeResolver (SRV-DNS01): installs DNS, creates partner.example.org and secure.example.net,
        signs secure.example.net with default DNSSEC settings, resolves via root hints and exports
        the public keys (keyset/dsset files) to -KeyPath.
    -Role PrimaryDC (DC01): records app01/intranet and five aged test records ws-old-01..05,
        aging 7/7 days with DC01 as scavenging server, scavenging enabled, forwarders with root-hint
        fallback, forest-replicated conditional forwarders for both partner zones, trust anchor
        imported from -KeySetFile.
    -Role SecondaryDC (DC02): forwarders only (zones arrive through AD replication).

.PARAMETER Role
    EdgeResolver, PrimaryDC or SecondaryDC.

.PARAMETER EdgeServer
    Address of SRV-DNS01 (default 10.0.100.12).

.PARAMETER Forwarder
    Optional upstream forwarders for the DCs (default: none, root hints only).

.PARAMETER KeySetFile
    PrimaryDC: keyset file exported from SRV-DNS01 for secure.example.net.

.PARAMETER KeyPath
    EdgeResolver: folder for exported keys (default C:\LabKeys).

.EXAMPLE
    .\Initialize-DnsHuntBaseline.ps1 -Role EdgeResolver -WhatIf

.EXAMPLE
    .\Initialize-DnsHuntBaseline.ps1 -Role PrimaryDC -KeySetFile C:\LabKeys\keyset-secure.example.net

.NOTES
    Lab: win-lab-03-01-03-dns-resolution-failure-hunt. Static review only - not executed on an emulator.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateSet('EdgeResolver', 'PrimaryDC', 'SecondaryDC')]
    [string]$Role,

    [ipaddress]$EdgeServer = '10.0.100.12',

    [ipaddress[]]$Forwarder = @(),

    [ValidateScript({ Test-Path -Path $_ -PathType Leaf })]
    [string]$KeySetFile,

    [string]$KeyPath = 'C:\LabKeys'
)

$ErrorActionPreference = 'Stop'
if (-not (Get-WindowsFeature -Name DNS).Installed) {
    if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Install DNS Server role')) {
        Install-WindowsFeature -Name DNS -IncludeManagementTools | Out-Null
    }
}
Import-Module DnsServer
$edge = $EdgeServer.IPAddressToString

function Set-LabForwarder {
    [CmdletBinding(SupportsShouldProcess)]
    param()
    if ($Forwarder.Count -gt 0) {
        if ($PSCmdlet.ShouldProcess('Forwarders', ($Forwarder -join ', ') + ' with root-hint fallback')) {
            Set-DnsServerForwarder -IPAddress $Forwarder -UseRootHint $true -Timeout 3
        }
    }
    else {
        $current = (Get-DnsServerForwarder).IPAddress
        if ($current -and $PSCmdlet.ShouldProcess('Forwarders', 'Remove all, resolve with root hints')) {
            Remove-DnsServerForwarder -IPAddress $current -Force
        }
        if ($PSCmdlet.ShouldProcess('Root hints', 'Enable UseRootHint')) {
            Set-DnsServerForwarder -UseRootHint $true
        }
    }
}

switch ($Role) {
    'EdgeResolver' {
        $zones = @{
            'partner.example.org' = @{ Name = 'app'; IP = '10.0.100.80' }
            'secure.example.net'  = @{ Name = 'www'; IP = '10.0.100.90' }
        }
        foreach ($z in $zones.Keys) {
            if (-not (Get-DnsServerZone -Name $z -ErrorAction SilentlyContinue)) {
                if ($PSCmdlet.ShouldProcess($z, 'Create file-backed primary zone')) {
                    Add-DnsServerPrimaryZone -Name $z -ZoneFile "$z.dns" -DynamicUpdate None
                    Add-DnsServerResourceRecordA -ZoneName $z -Name $zones[$z].Name -IPv4Address $zones[$z].IP
                }
            }
        }
        if (-not (Get-DnsServerZone -Name 'secure.example.net').IsSigned) {
            if ($PSCmdlet.ShouldProcess('secure.example.net', 'Sign zone (default KSK/ZSK, NSEC3)')) {
                Invoke-DnsServerZoneSign -ZoneName 'secure.example.net' -SignWithDefault -Force
            }
        }
        Set-LabForwarder
        if ($PSCmdlet.ShouldProcess($KeyPath, 'Export DNSKEY/DS sets of secure.example.net')) {
            New-Item -Path $KeyPath -ItemType Directory -Force | Out-Null
            Export-DnsServerDnsSecPublicKey -ZoneName 'secure.example.net' -Path $KeyPath
            Get-ChildItem -Path $KeyPath | Format-Table Name, Length -AutoSize
        }
    }
    'PrimaryDC' {
        $zone = 'corp.example.com'
        $records = @(@{ N = 'app01'; IP = '10.0.100.70' }, @{ N = 'intranet'; IP = '10.0.100.40' })
        foreach ($r in $records) {
            if (-not (Get-DnsServerResourceRecord -ZoneName $zone -Name $r.N -RRType A -ErrorAction SilentlyContinue)) {
                if ($PSCmdlet.ShouldProcess("$($r.N).$zone", "Add static A $($r.IP)")) {
                    Add-DnsServerResourceRecordA -ZoneName $zone -Name $r.N -IPv4Address $r.IP
                }
            }
        }
        foreach ($i in 1..5) {
            $n = 'ws-old-{0:D2}' -f $i
            if (-not (Get-DnsServerResourceRecord -ZoneName $zone -Name $n -RRType A -ErrorAction SilentlyContinue)) {
                if ($PSCmdlet.ShouldProcess("$n.$zone", 'Add aged (scavengeable) A record')) {
                    Add-DnsServerResourceRecordA -ZoneName $zone -Name $n -IPv4Address "10.0.100.$(200 + $i)" -AgeRecord
                }
            }
        }
        if ($PSCmdlet.ShouldProcess($zone, 'Aging 7/7 days, scavenge server 10.0.100.10; server scavenging every 7 days')) {
            Set-DnsServerZoneAging -Name $zone -Aging $true -NoRefreshInterval '7.00:00:00' -RefreshInterval '7.00:00:00' `
                -ScavengeServers '10.0.100.10'
            Set-DnsServerScavenging -ScavengingState $true -ScavengingInterval '7.00:00:00'
        }
        Set-LabForwarder
        foreach ($cf in 'partner.example.org', 'secure.example.net') {
            if (-not (Get-DnsServerZone -Name $cf -ErrorAction SilentlyContinue)) {
                if ($PSCmdlet.ShouldProcess($cf, "Forest-replicated conditional forwarder to $edge")) {
                    Add-DnsServerConditionalForwarderZone -Name $cf -MasterServers $edge -ReplicationScope Forest
                }
            }
        }
        if ($KeySetFile -and $PSCmdlet.ShouldProcess('secure.example.net', "Import trust anchor from $KeySetFile")) {
            Import-DnsServerTrustAnchor -KeySetFile $KeySetFile
        }
        elseif (-not $KeySetFile) {
            Write-Warning 'No -KeySetFile given: secure.example.net will resolve but will not be validated.'
        }
    }
    'SecondaryDC' {
        Set-LabForwarder
    }
}

Get-DnsServerZone | Format-Table ZoneName, ZoneType, IsDsIntegrated, IsSigned -AutoSize
