#Requires -Version 5.1
#Requires -RunAsAdministrator
#Requires -Modules DnsServer
<#
.SYNOPSIS
    Configures DC01 for lab win-lab-03-01-dns-zones-dnssec.

.DESCRIPTION
    Idempotently builds the primary DNS configuration on the forest root DC:
      - secure dynamic updates on the AD-integrated zone and an AD-integrated reverse zone
      - static A/PTR/CNAME records
      - file-backed zone lab.example.net with transfers + NOTIFY restricted to the secondary
      - forest-replicated conditional forwarder for the partner domain
      - global forwarders with root-hint fallback
      - aging/scavenging aligned with an 8-day DHCP lease
      - DNS policy (client subnet + zone scope) for the lab client range
      - DNSSEC signing with default parameters and trust-anchor distribution
    Every change is wrapped in ShouldProcess, so -WhatIf shows the plan without changing anything.

.PARAMETER ZoneName
    AD-integrated forward zone. Default corp.example.com.

.PARAMETER ReverseNetworkId
    Network for the AD-integrated reverse zone. Default 10.0.100.0/24.

.PARAMETER SecondaryServer
    IPv4 address of the server allowed to transfer lab.example.net.

.PARAMETER PartnerServer
    IPv4 address of the DNS server authoritative for partner.example.org.

.PARAMETER Forwarder
    One or more global forwarder addresses.

.PARAMETER PolicyClientSubnet
    Client subnet (CIDR) that receives the test intranet address.

.PARAMETER SkipDnsSec
    Do not sign the zone (useful when repeating the troubleshooting exercises).

.EXAMPLE
    .\Initialize-DnsLabPrimary.ps1 -SecondaryServer 10.0.100.12 -PartnerServer 10.0.100.12 -Forwarder 192.0.2.53,198.51.100.53 -WhatIf

.NOTES
    Lab: win-lab-03-01-dns-zones-dnssec. Static review only - not executed on a hypervisor.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidatePattern('^[a-z0-9.-]+$')]
    [string]$ZoneName = 'corp.example.com',

    [ValidatePattern('^\d{1,3}(\.\d{1,3}){3}/\d{1,2}$')]
    [string]$ReverseNetworkId = '10.0.100.0/24',

    [Parameter(Mandatory)]
    [ipaddress]$SecondaryServer,

    [Parameter(Mandatory)]
    [ipaddress]$PartnerServer,

    [ValidateCount(1, 4)]
    [ipaddress[]]$Forwarder = @('192.0.2.53', '198.51.100.53'),

    [ValidatePattern('^\d{1,3}(\.\d{1,3}){3}/\d{1,2}$')]
    [string]$PolicyClientSubnet = '10.0.100.48/28',

    [switch]$SkipDnsSec
)

$ErrorActionPreference = 'Stop'
$labZone = 'lab.example.net'
$partnerZone = 'partner.example.org'

function Add-LabARecord {
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$Zone, [string]$Name, [string]$Address, [switch]$CreatePtr)
    $existing = Get-DnsServerResourceRecord -ZoneName $Zone -Name $Name -RRType A -ErrorAction SilentlyContinue
    if ($existing) { Write-Verbose "A $Name.$Zone already exists"; return }
    if ($PSCmdlet.ShouldProcess("$Name.$Zone", "Add A record $Address")) {
        Add-DnsServerResourceRecordA -ZoneName $Zone -Name $Name -IPv4Address $Address -CreatePtr:$CreatePtr
    }
}

# 1. Secure updates on the AD zone and an AD-integrated reverse zone
$zone = Get-DnsServerZone -Name $ZoneName
if (-not $zone.IsDsIntegrated) { throw "$ZoneName is not AD-integrated; run this on a domain controller." }
if ($zone.DynamicUpdate -ne 'Secure' -and $PSCmdlet.ShouldProcess($ZoneName, 'Set DynamicUpdate Secure')) {
    Set-DnsServerPrimaryZone -Name $ZoneName -DynamicUpdate Secure
}
$octets = ($ReverseNetworkId -split '/')[0].Split('.')
$reverseZone = '{0}.{1}.{2}.in-addr.arpa' -f $octets[2], $octets[1], $octets[0]
if (-not (Get-DnsServerZone -Name $reverseZone -ErrorAction SilentlyContinue)) {
    if ($PSCmdlet.ShouldProcess($reverseZone, 'Create AD-integrated reverse zone')) {
        Add-DnsServerPrimaryZone -NetworkId $ReverseNetworkId -ReplicationScope Domain -DynamicUpdate Secure
    }
}

# 2. Static records
Add-LabARecord -Zone $ZoneName -Name 'intranet' -Address '10.0.100.40' -CreatePtr
Add-LabARecord -Zone $ZoneName -Name 'srv-dns01' -Address $SecondaryServer.IPAddressToString -CreatePtr
if (-not (Get-DnsServerResourceRecord -ZoneName $ZoneName -Name 'www' -RRType CName -ErrorAction SilentlyContinue)) {
    if ($PSCmdlet.ShouldProcess("www.$ZoneName", 'Add CNAME to intranet')) {
        Add-DnsServerResourceRecordCName -ZoneName $ZoneName -Name 'www' -HostNameAlias "intranet.$ZoneName"
    }
}

# 3. File-backed zone with restricted transfers and NOTIFY
if (-not (Get-DnsServerZone -Name $labZone -ErrorAction SilentlyContinue)) {
    if ($PSCmdlet.ShouldProcess($labZone, 'Create file-backed primary zone')) {
        Add-DnsServerPrimaryZone -Name $labZone -ZoneFile "$labZone.dns" -DynamicUpdate None
    }
}
Add-LabARecord -Zone $labZone -Name 'web' -Address '10.0.100.60'
Add-LabARecord -Zone $labZone -Name 'build' -Address '10.0.100.61'
if ($PSCmdlet.ShouldProcess($labZone, "Allow transfers and NOTIFY only to $SecondaryServer")) {
    Set-DnsServerPrimaryZone -Name $labZone -SecureSecondaries TransferToSecureServers `
        -SecondaryServers $SecondaryServer.IPAddressToString -Notify NotifyServers `
        -NotifyServers $SecondaryServer.IPAddressToString
}

# 4. Conditional forwarder, replicated to every DNS server in the forest
if (-not (Get-DnsServerZone -Name $partnerZone -ErrorAction SilentlyContinue)) {
    if ($PSCmdlet.ShouldProcess($partnerZone, "Add conditional forwarder to $PartnerServer")) {
        Add-DnsServerConditionalForwarderZone -Name $partnerZone -MasterServers $PartnerServer.IPAddressToString `
            -ReplicationScope Forest
    }
}

# 5. Global forwarders with root-hint fallback
if ($PSCmdlet.ShouldProcess('DNS server', "Set forwarders $($Forwarder -join ', ')")) {
    Set-DnsServerForwarder -IPAddress ($Forwarder | ForEach-Object IPAddressToString) -UseRootHint $true -Timeout 3
}

# 6. Aging (4d + 4d > 8-day lease) and scavenging on this server only
if ($PSCmdlet.ShouldProcess($ZoneName, 'Enable aging 4d/4d and server scavenging every 7 days')) {
    Set-DnsServerZoneAging -Name $ZoneName -Aging $true -NoRefreshInterval ([timespan]'4.00:00:00') `
        -RefreshInterval ([timespan]'4.00:00:00')
    Set-DnsServerScavenging -ScavengingState $true -ScavengingInterval ([timespan]'7.00:00:00')
}

# 7. DNS policy: lab clients receive the test intranet address
if (-not (Get-DnsServerClientSubnet -Name 'LabClients' -ErrorAction SilentlyContinue)) {
    if ($PSCmdlet.ShouldProcess('LabClients', "Add client subnet $PolicyClientSubnet")) {
        Add-DnsServerClientSubnet -Name 'LabClients' -IPv4Subnet $PolicyClientSubnet
    }
}
if (-not (Get-DnsServerZoneScope -ZoneName $ZoneName | Where-Object ZoneScope -eq 'LabScope')) {
    if ($PSCmdlet.ShouldProcess($ZoneName, 'Add zone scope LabScope with intranet -> 10.0.100.41')) {
        Add-DnsServerZoneScope -ZoneName $ZoneName -Name 'LabScope'
        Add-DnsServerResourceRecord -ZoneName $ZoneName -ZoneScope 'LabScope' -A -Name 'intranet' -IPv4Address '10.0.100.41'
    }
}
if (-not (Get-DnsServerQueryResolutionPolicy -ZoneName $ZoneName -Name 'LabIntranet' -ErrorAction SilentlyContinue)) {
    if ($PSCmdlet.ShouldProcess('LabIntranet', 'Add query resolution policy')) {
        Add-DnsServerQueryResolutionPolicy -Name 'LabIntranet' -Action ALLOW -ZoneName $ZoneName `
            -ClientSubnet 'EQ,LabClients' -Fqdn "EQ,intranet.$ZoneName" -ZoneScope 'LabScope,1'
    }
}

# 8. DNSSEC
if (-not $SkipDnsSec) {
    if (-not (Get-DnsServerZone -Name $ZoneName).IsSigned) {
        if ($PSCmdlet.ShouldProcess($ZoneName, 'Sign zone with DNSSEC defaults (RSA/SHA-256, NSEC3)')) {
            Invoke-DnsServerZoneSign -ZoneName $ZoneName -SignWithDefault -Force
        }
    }
    if ($PSCmdlet.ShouldProcess($ZoneName, 'Distribute DNSKEY trust anchor through AD')) {
        Set-DnsServerDnsSecZoneSetting -ZoneName $ZoneName -DistributeTrustAnchor DnsKey
    }
}

Get-DnsServerZone | Select-Object ZoneName, ZoneType, IsDsIntegrated, IsSigned, DynamicUpdate | Format-Table -AutoSize
