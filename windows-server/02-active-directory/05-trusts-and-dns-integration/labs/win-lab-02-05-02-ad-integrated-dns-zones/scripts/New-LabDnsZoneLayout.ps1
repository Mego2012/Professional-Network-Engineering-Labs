<#
.SYNOPSIS
    Builds the AD-integrated DNS layout of lab win-lab-02-05-02-ad-integrated-dns-zones on DC01.

.DESCRIPTION
    Run on DC01 as a member of Enterprise Admins (custom partitions and Forest-scope zones need it).
    Steps (select with -Step, default All):
      Reverse     100.0.10.in-addr.arpa, replication scope Forest, secure dynamic updates only
      Partition   custom application directory partition hq.dns.corp.example.com, enlisted on DC01 and DC02,
                  and zone infra.corp.example.com stored in it (replication scope Custom)
      Records     static A (with PTR), CNAME and TXT records in corp.example.com and infra.corp.example.com
      Delegation  delegates apps.corp.example.com to srv01.corp.example.com (glue 10.0.100.20)
      Stub        AD-integrated stub zone partner.example.org (scope Domain), masters = SRV01
    Each change honours -WhatIf; objects that already exist are skipped.

.PARAMETER Step
    One or more of All, Reverse, Partition, Records, Delegation, Stub.

.PARAMETER PartnerDc
    Second DNS server/DC to enlist in the custom partition. Default DC02.

.PARAMETER DelegationServerIp
    Glue address for the apps delegation (SRV01).

.EXAMPLE
    .\New-LabDnsZoneLayout.ps1 -WhatIf

.EXAMPLE
    .\New-LabDnsZoneLayout.ps1 -Step Reverse, Partition

.NOTES
    Lab: win-lab-02-05-02-ad-integrated-dns-zones. Validation status: static review - not executed.
    Run Install-LabDelegatedDns.ps1 on SRV01 before the Delegation and Stub steps.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateSet('All', 'Reverse', 'Partition', 'Records', 'Delegation', 'Stub')]
    [string[]]$Step = 'All',
    [string]$PartnerDc = 'DC02',
    [string]$DelegationServerIp = '10.0.100.20'
)

$ErrorActionPreference = 'Stop'
Import-Module DnsServer, ActiveDirectory
$domain = (Get-ADDomain).DNSRoot                       # corp.example.com
$partition = "hq.dns.$domain"
$infraZone = "infra.$domain"
function Test-LabStep([string]$Name) { $Step -contains 'All' -or $Step -contains $Name }

if (Test-LabStep 'Reverse') {
    if (-not (Get-DnsServerZone -Name '100.0.10.in-addr.arpa' -ErrorAction SilentlyContinue)) {
        if ($PSCmdlet.ShouldProcess('100.0.10.in-addr.arpa', 'Add AD-integrated reverse zone (Forest, Secure updates)')) {
            Add-DnsServerPrimaryZone -NetworkId '10.0.100.0/24' -ReplicationScope Forest -DynamicUpdate Secure
        }
    }
}

if (Test-LabStep 'Partition') {
    if (-not (Get-DnsServerDirectoryPartition -Name $partition -ErrorAction SilentlyContinue)) {
        if ($PSCmdlet.ShouldProcess($partition, 'Create application directory partition')) {
            Add-DnsServerDirectoryPartition -Name $partition
        }
    }
    if ($PSCmdlet.ShouldProcess("$partition on $PartnerDc", 'Enlist DNS server in partition')) {
        $p = Get-DnsServerDirectoryPartition -Name $partition -ComputerName $PartnerDc -ErrorAction SilentlyContinue
        if (-not $p -or $p.Flags -notmatch 'Enlisted') {
            Register-DnsServerDirectoryPartition -Name $partition -ComputerName $PartnerDc
        }
    }
    if (-not (Get-DnsServerZone -Name $infraZone -ErrorAction SilentlyContinue)) {
        if ($PSCmdlet.ShouldProcess($infraZone, "Add zone in custom partition $partition")) {
            Add-DnsServerPrimaryZone -Name $infraZone -ReplicationScope Custom -DirectoryPartitionName $partition `
                -DynamicUpdate Secure
        }
    }
}

if (Test-LabStep 'Records') {
    $records = @(
        @{ Zone = $domain; Name = 'intranet'; Type = 'A' },
        @{ Zone = $domain; Name = 'files'; Type = 'CName' },
        @{ Zone = $domain; Name = 'lab-owner'; Type = 'Txt' },
        @{ Zone = $infraZone; Name = 'monitor'; Type = 'A' }
    )
    foreach ($r in $records) {
        if (Get-DnsServerResourceRecord -ZoneName $r.Zone -Name $r.Name -RRType $r.Type -ErrorAction SilentlyContinue) { continue }
        if (-not $PSCmdlet.ShouldProcess("$($r.Name).$($r.Zone)", "Add static $($r.Type) record")) { continue }
        switch ($r.Name) {
            'intranet' { Add-DnsServerResourceRecordA -ZoneName $domain -Name intranet -IPv4Address 10.0.100.20 -CreatePtr }
            'files' { Add-DnsServerResourceRecordCName -ZoneName $domain -Name files -HostNameAlias "srv01.$domain" }
            'lab-owner' {
                Add-DnsServerResourceRecord -ZoneName $domain -Name lab-owner -Txt -DescriptiveText 'Owner: Infrastructure team'
            }
            'monitor' { Add-DnsServerResourceRecordA -ZoneName $infraZone -Name monitor -IPv4Address 10.0.100.20 }
        }
    }
}

if (Test-LabStep 'Delegation') {
    if (-not (Get-DnsServerZoneDelegation -Name $domain -ChildZoneName apps -ErrorAction SilentlyContinue)) {
        if ($PSCmdlet.ShouldProcess("apps.$domain", "Delegate to srv01.$domain ($DelegationServerIp)")) {
            Add-DnsServerZoneDelegation -Name $domain -ChildZoneName apps -NameServer "srv01.$domain" `
                -IPAddress $DelegationServerIp
        }
    }
}

if (Test-LabStep 'Stub') {
    if (-not (Get-DnsServerZone -Name 'partner.example.org' -ErrorAction SilentlyContinue)) {
        if ($PSCmdlet.ShouldProcess('partner.example.org', "Add AD-integrated stub zone, master $DelegationServerIp")) {
            Add-DnsServerStubZone -Name 'partner.example.org' -MasterServers $DelegationServerIp -ReplicationScope Domain
        }
    }
}

Get-DnsServerZone | Where-Object { -not $_.IsAutoCreated } |
    Select-Object ZoneName, ZoneType, IsDsIntegrated, ReplicationScope, DirectoryPartitionName, DynamicUpdate
