#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Builds the dual-homed edge DNS server SRV-DNS02 for lab 03-01-02.

.DESCRIPTION
    Installs the DNS Server role and configures:
      - primary zone branch.corp.example.com (delegated from DC01) with a resolvable NS record,
        transfers and NOTIFY restricted to the parent DC;
      - split-brain zone portal.example.net: default scope = public answers, zone scope
        'internal' = private answers, selected by the receiving interface;
      - recursion disabled in the default recursion scope and enabled for the internal interface;
      - a server-level zone transfer policy that ignores transfers requested on the DMZ address;
      - a query resolution policy that drops queries for *.malware.example;
      - Response Rate Limiting (LogOnly by default) with an exception for the internal subnet.
    Every change honours -WhatIf. The script is idempotent where the DnsServer module allows it.

.PARAMETER InternalAddress
    IPv4 address of the LAN interface (default 10.0.100.13).

.PARAMETER DmzAddress
    IPv4 address of the DMZ/Internet interface (default 203.0.113.53).

.PARAMETER SecondaryServer
    The only server allowed to transfer branch.corp.example.com (DC01, default 10.0.100.10).

.PARAMETER InternalSubnet
    Internal subnet used for the RRL exception list (default 10.0.100.0/24).

.PARAMETER EnforceRrl
    Set RRL to Enable instead of LogOnly.

.EXAMPLE
    .\Initialize-EdgeDnsServer.ps1 -WhatIf

.EXAMPLE
    .\Initialize-EdgeDnsServer.ps1 -InternalAddress 10.0.100.13 -DmzAddress 203.0.113.53 -SecondaryServer 10.0.100.10

.NOTES
    Lab: win-lab-03-01-02-dns-split-brain-delegation. Static review only - not executed on an emulator.
    Reference: https://learn.microsoft.com/windows-server/networking/dns/deploy/split-brain-dns-deployment
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ipaddress]$InternalAddress = '10.0.100.13',
    [ipaddress]$DmzAddress = '203.0.113.53',
    [ipaddress]$SecondaryServer = '10.0.100.10',
    [ValidatePattern('^\d{1,3}(\.\d{1,3}){3}/\d{1,2}$')]
    [string]$InternalSubnet = '10.0.100.0/24',
    [switch]$EnforceRrl
)

$ErrorActionPreference = 'Stop'
$child = 'branch.corp.example.com'
$portal = 'portal.example.net'
$nsName = 'srv-dns02.corp.example.com.'
$int = $InternalAddress.IPAddressToString
$dmz = $DmzAddress.IPAddressToString

# 1. Role ---------------------------------------------------------------------------------
if (-not (Get-WindowsFeature -Name DNS).Installed) {
    if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Install DNS Server role')) {
        Install-WindowsFeature -Name DNS -IncludeManagementTools | Out-Null
    }
}
Import-Module DnsServer

# 2. Delegated child zone -----------------------------------------------------------------
if (-not (Get-DnsServerZone -Name $child -ErrorAction SilentlyContinue)) {
    if ($PSCmdlet.ShouldProcess($child, 'Create file-backed primary zone')) {
        Add-DnsServerPrimaryZone -Name $child -ZoneFile "$child.dns" -DynamicUpdate None
        Add-DnsServerResourceRecordA -ZoneName $child -Name 'fs01' -IPv4Address '10.1.100.40'
    }
}
$ns = Get-DnsServerResourceRecord -ZoneName $child -RRType NS -Name '@' -ErrorAction SilentlyContinue
if (-not ($ns | Where-Object { $_.RecordData.NameServer -eq $nsName })) {
    if ($PSCmdlet.ShouldProcess($child, "Set NS record to $nsName (must match the parent delegation)")) {
        Add-DnsServerResourceRecord -ZoneName $child -NS -Name '@' -NameServer $nsName
        $ns | Where-Object { $_.RecordData.NameServer -ne $nsName } |
            Remove-DnsServerResourceRecord -ZoneName $child -Force
    }
}
if ($PSCmdlet.ShouldProcess($child, "Allow transfer and NOTIFY only to $SecondaryServer")) {
    Set-DnsServerPrimaryZone -Name $child -SecureSecondaries TransferToSecureServers `
        -SecondaryServers $SecondaryServer.IPAddressToString -Notify NotifyServers `
        -NotifyServers $SecondaryServer.IPAddressToString
}

# 3. Split-brain zone -----------------------------------------------------------------------
$records = @(
    @{ Name = 'www'; Public = '203.0.113.80'; Private = '10.0.100.80' },
    @{ Name = 'api'; Public = '203.0.113.81'; Private = '10.0.100.81' }
)
if (-not (Get-DnsServerZone -Name $portal -ErrorAction SilentlyContinue)) {
    if ($PSCmdlet.ShouldProcess($portal, 'Create file-backed primary zone with public records')) {
        Add-DnsServerPrimaryZone -Name $portal -ZoneFile "$portal.dns" -DynamicUpdate None
        foreach ($r in $records) { Add-DnsServerResourceRecordA -ZoneName $portal -Name $r.Name -IPv4Address $r.Public }
    }
}
if (-not (Get-DnsServerZoneScope -ZoneName $portal -ErrorAction SilentlyContinue | Where-Object ZoneScope -eq 'internal')) {
    if ($PSCmdlet.ShouldProcess("$portal/internal", 'Create zone scope with private records')) {
        Add-DnsServerZoneScope -ZoneName $portal -Name 'internal'
        foreach ($r in $records) {
            Add-DnsServerResourceRecord -ZoneName $portal -ZoneScope 'internal' -A -Name $r.Name -IPv4Address $r.Private
        }
    }
}
if (-not (Get-DnsServerQueryResolutionPolicy -ZoneName $portal -ErrorAction SilentlyContinue |
        Where-Object Name -eq 'SplitBrainZonePolicy')) {
    if ($PSCmdlet.ShouldProcess('SplitBrainZonePolicy', "Answer from scope 'internal' on interface $int")) {
        Add-DnsServerQueryResolutionPolicy -Name 'SplitBrainZonePolicy' -Action ALLOW -ZoneName $portal `
            -ServerInterfaceIP "EQ,$int" -ZoneScope 'internal,1'
    }
}

# 4. Recursion scopes --------------------------------------------------------------------
if ($PSCmdlet.ShouldProcess('Recursion scope .', 'Disable recursion by default (no open resolver)')) {
    Set-DnsServerRecursionScope -Name '.' -EnableRecursion $false
}
if (-not (Get-DnsServerRecursionScope | Where-Object Name -eq 'InternalRecursionScope')) {
    if ($PSCmdlet.ShouldProcess('InternalRecursionScope', 'Create recursion scope with recursion enabled')) {
        Add-DnsServerRecursionScope -Name 'InternalRecursionScope' -EnableRecursion $true
    }
}
$serverPolicies = @(Get-DnsServerQueryResolutionPolicy -ErrorAction SilentlyContinue)
if (-not ($serverPolicies | Where-Object Name -eq 'BlockMalwareDomain')) {
    if ($PSCmdlet.ShouldProcess('BlockMalwareDomain', 'Ignore queries for *.malware.example')) {
        Add-DnsServerQueryResolutionPolicy -Name 'BlockMalwareDomain' -Action IGNORE `
            -FQDN 'EQ,*.malware.example' -ProcessingOrder 1
    }
}
if (-not ($serverPolicies | Where-Object Name -eq 'SplitBrainRecursionPolicy')) {
    if ($PSCmdlet.ShouldProcess('SplitBrainRecursionPolicy', "Allow recursion on interface $int")) {
        Add-DnsServerQueryResolutionPolicy -Name 'SplitBrainRecursionPolicy' -Action ALLOW -ApplyOnRecursion `
            -RecursionScope 'InternalRecursionScope' -ServerInterfaceIP "EQ,$int"
    }
}

# 5. Zone transfer policy ----------------------------------------------------------------
if (-not (Get-DnsServerZoneTransferPolicy -ErrorAction SilentlyContinue | Where-Object Name -eq 'DenyDmzTransfers')) {
    if ($PSCmdlet.ShouldProcess('DenyDmzTransfers', "Ignore AXFR/IXFR received on $dmz")) {
        Add-DnsServerZoneTransferPolicy -Name 'DenyDmzTransfers' -Action IGNORE -ServerInterfaceIP "EQ,$dmz"
    }
}

# 6. Response Rate Limiting --------------------------------------------------------------
if (-not (Get-DnsServerClientSubnet -ErrorAction SilentlyContinue | Where-Object Name -eq 'InternalNet')) {
    if ($PSCmdlet.ShouldProcess('InternalNet', "Create client subnet $InternalSubnet")) {
        Add-DnsServerClientSubnet -Name 'InternalNet' -IPv4Subnet $InternalSubnet
    }
}
if (-not (Get-DnsServerResponseRateLimitingExceptionlist -ErrorAction SilentlyContinue | Where-Object Name -eq 'InternalResolvers')) {
    if ($PSCmdlet.ShouldProcess('InternalResolvers', 'Exempt internal subnet from RRL')) {
        Add-DnsServerResponseRateLimitingExceptionlist -Name 'InternalResolvers' -ClientSubnet 'EQ,InternalNet'
    }
}
$mode = if ($EnforceRrl) { 'Enable' } else { 'LogOnly' }
if ($PSCmdlet.ShouldProcess('Response Rate Limiting', "Set mode $mode")) {
    Set-DnsServerResponseRateLimiting -Mode $mode -ResponsesPerSec 5 -ErrorsPerSec 5 -WindowInSec 5 -Force
}

Get-DnsServerZone | Format-Table ZoneName, ZoneType, IsDsIntegrated -AutoSize
Get-DnsServerRecursionScope | Format-Table Name, EnableRecursion -AutoSize
