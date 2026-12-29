<#
.SYNOPSIS
    In-guest script for DC01 (simulated on-premises DNS): DNS role, zone corp.example.com, records, and the
    conditional forwarder for Azure private names.

.DESCRIPTION
    Sent with Invoke-AzVMRunCommand. Idempotent. -InboundEndpoint is the DNS Private Resolver inbound endpoint IP.
    The server keeps root hints for Internet names (like a real on-premises server, it cannot use 168.63.129.16
    for the Azure private zone because that zone is not linked to its network).
    Uses a file-backed primary zone so that the lab does not need a full AD DS promotion; in production the zone
    is AD-integrated and the forwarder uses -ReplicationScope Forest.

.NOTES
    Lab: win-lab-06-04-01-hybrid-dns-private-resolver-basics. Static review only - not executed.
#>
param(
    [string]$InboundEndpoint = '10.20.252.4',
    [switch]$SkipForwarder
)
$ErrorActionPreference = 'Stop'
if (-not (Get-WindowsFeature DNS).Installed) { Install-WindowsFeature DNS -IncludeManagementTools | Out-Null }

if (-not (Get-DnsServerZone -Name corp.example.com -ErrorAction SilentlyContinue)) {
    Add-DnsServerPrimaryZone -Name corp.example.com -ZoneFile corp.example.com.dns
}
foreach ($r in @(@{ n = 'dc01'; ip = '10.0.100.10' }, @{ n = 'srv01'; ip = '10.0.100.20' }, @{ n = 'intranet'; ip = '10.0.100.20' })) {
    if (-not (Get-DnsServerResourceRecord -ZoneName corp.example.com -Name $r.n -RRType A -ErrorAction SilentlyContinue)) {
        Add-DnsServerResourceRecordA -ZoneName corp.example.com -Name $r.n -IPv4Address $r.ip
    }
}
# Allow queries from the Azure resolver's outbound endpoint subnet and the hub through Windows Firewall
if (-not (Get-NetFirewallRule -DisplayName 'Lab DNS from Azure' -ErrorAction SilentlyContinue)) {
    New-NetFirewallRule -DisplayName 'Lab DNS from Azure' -Direction Inbound -Protocol UDP -LocalPort 53 -RemoteAddress 10.20.0.0/16 -Action Allow | Out-Null
    New-NetFirewallRule -DisplayName 'Lab DNS from Azure TCP' -Direction Inbound -Protocol TCP -LocalPort 53 -RemoteAddress 10.20.0.0/16 -Action Allow | Out-Null
}
if (-not $SkipForwarder) {
    $cf = Get-DnsServerZone -Name azure.corp.example.com -ErrorAction SilentlyContinue
    if ($cf) { Set-DnsServerConditionalForwarderZone -Name azure.corp.example.com -MasterServers $InboundEndpoint }
    else { Add-DnsServerConditionalForwarderZone -Name azure.corp.example.com -MasterServers $InboundEndpoint }
}
Clear-DnsServerCache -Force
Get-DnsServerZone | Where-Object { -not $_.IsAutoCreated } | Format-Table ZoneName, ZoneType, MasterServers -AutoSize | Out-String
