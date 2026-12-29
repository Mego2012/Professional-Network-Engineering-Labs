#Requires -Version 5.1
#Requires -Modules DnsServer
<#
.SYNOPSIS
    On DC01 (AD-integrated DNS for corp.example.com): forest-wide conditional forwarders that send Azure private
    names and the public blob service zone to the DNS Private Resolver inbound endpoint.

.DESCRIPTION
    Forwarding the PUBLIC service zone (blob.core.windows.net) lets Azure DNS follow the CNAME to the privatelink
    zone and return the private endpoint IP. No privatelink zone is created on-premises.

.EXAMPLE
    .\Set-LabHqDnsForwarders.ps1 -InboundEndpoint 10.20.252.4 -WhatIf

.NOTES
    Lab: win-lab-06-04-02-rras-s2s-vpn-hybrid-dns. Static review only - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ipaddress]$InboundEndpoint = '10.20.252.4',
    [string[]]$Zone = @('azure.corp.example.com', 'blob.core.windows.net')
)

$ErrorActionPreference = 'Stop'
foreach ($z in $Zone) {
    $existing = Get-DnsServerZone -Name $z -ErrorAction SilentlyContinue
    if ($existing -and $existing.ZoneType -ne 'Forwarder') { Write-Warning "$z exists as $($existing.ZoneType) zone - review it first"; continue }
    if ($PSCmdlet.ShouldProcess($z, "Conditional forwarder -> $InboundEndpoint (forest scope)")) {
        if ($existing) { Set-DnsServerConditionalForwarderZone -Name $z -MasterServers $InboundEndpoint.IPAddressToString }
        else { Add-DnsServerConditionalForwarderZone -Name $z -MasterServers $InboundEndpoint.IPAddressToString -ReplicationScope Forest }
    }
}
Clear-DnsServerCache -Force
Get-DnsServerZone | Where-Object ZoneType -eq 'Forwarder' | Format-Table ZoneName, MasterServers, IsDsIntegrated, ReplicationScope -AutoSize
