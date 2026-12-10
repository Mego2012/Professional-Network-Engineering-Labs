<#
.SYNOPSIS
    Installs the DNS Server role on SRV01 and creates the two file-backed zones of lab win-lab-02-05-02.

.DESCRIPTION
    Run on SRV01 (CORP member, local administrator). The script:
      1. Installs the DNS Server role (the role adds its own inbound firewall rules).
      2. Forwards everything it is not authoritative for to the CORP DCs.
      3. Creates the standard primary zone apps.corp.example.com (file apps.corp.example.com.dns) with
         portal (A) and www (CNAME) - this zone is delegated from corp.example.com by DC01.
      4. Creates the standard primary zone partner.example.org with ns1/www/mail and an MX record, and allows
         zone transfers (needed by the stub zone) only to the CORP DNS servers.
    Every change honours -WhatIf. Records that already exist are left alone.

.PARAMETER DelegatedZone
    Zone delegated from corp.example.com. Default apps.corp.example.com.

.PARAMETER PartnerZone
    Zone that DC01 will load as a stub zone. Default partner.example.org.

.PARAMETER CorpDnsServer
    CORP DNS servers used as forwarders and allowed as zone-transfer partners.

.PARAMETER SelfAddress
    SRV01's address, used for the in-zone records.

.EXAMPLE
    .\Install-LabDelegatedDns.ps1 -WhatIf

.EXAMPLE
    .\Install-LabDelegatedDns.ps1

.NOTES
    Lab: win-lab-02-05-02-ad-integrated-dns-zones. Validation status: static review - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$DelegatedZone = 'apps.corp.example.com',
    [string]$PartnerZone = 'partner.example.org',
    [string[]]$CorpDnsServer = @('10.0.100.10', '10.0.100.11'),
    [string]$SelfAddress = '10.0.100.20'
)

$ErrorActionPreference = 'Stop'

if (-not (Get-WindowsFeature -Name DNS).Installed) {
    if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Install-WindowsFeature DNS -IncludeManagementTools')) {
        Install-WindowsFeature -Name DNS -IncludeManagementTools | Out-Null
    }
}
if (-not (Get-Module -ListAvailable -Name DnsServer)) {
    Write-Warning 'DnsServer module not present yet (WhatIf run?) - stopping here.'
    return
}
Import-Module DnsServer

if ($PSCmdlet.ShouldProcess('DNS Server', "Set forwarders $($CorpDnsServer -join ', ')")) {
    Set-DnsServerForwarder -IPAddress $CorpDnsServer -UseRootHint $false
}

function Add-LabZoneIfMissing {
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$Name)
    if (-not (Get-DnsServerZone -Name $Name -ErrorAction SilentlyContinue)) {
        if ($PSCmdlet.ShouldProcess($Name, 'Add-DnsServerPrimaryZone (file-backed)')) {
            Add-DnsServerPrimaryZone -Name $Name -ZoneFile "$Name.dns" -DynamicUpdate None
        }
    }
}

function Add-LabRecordIfMissing {
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$Zone, [string]$Name, [string]$Type, [scriptblock]$Create)
    $existing = Get-DnsServerResourceRecord -ZoneName $Zone -Name $Name -RRType $Type -ErrorAction SilentlyContinue
    if (-not $existing -and $PSCmdlet.ShouldProcess("$Name.$Zone", "Add $Type record")) {
        & $Create
    }
}

Add-LabZoneIfMissing -Name $DelegatedZone
Add-LabZoneIfMissing -Name $PartnerZone
if ($WhatIfPreference) { return }

# apps.corp.example.com
Add-LabRecordIfMissing -Zone $DelegatedZone -Name 'portal' -Type A -Create {
    Add-DnsServerResourceRecordA -ZoneName $DelegatedZone -Name 'portal' -IPv4Address $SelfAddress
}
Add-LabRecordIfMissing -Zone $DelegatedZone -Name 'www' -Type CName -Create {
    Add-DnsServerResourceRecordCName -ZoneName $DelegatedZone -Name 'www' -HostNameAlias "portal.$DelegatedZone"
}

# partner.example.org
Add-LabRecordIfMissing -Zone $PartnerZone -Name 'ns1' -Type A -Create {
    Add-DnsServerResourceRecordA -ZoneName $PartnerZone -Name 'ns1' -IPv4Address $SelfAddress
}
Add-LabRecordIfMissing -Zone $PartnerZone -Name 'www' -Type A -Create {
    Add-DnsServerResourceRecordA -ZoneName $PartnerZone -Name 'www' -IPv4Address $SelfAddress
}
Add-LabRecordIfMissing -Zone $PartnerZone -Name 'mail' -Type A -Create {
    Add-DnsServerResourceRecordA -ZoneName $PartnerZone -Name 'mail' -IPv4Address $SelfAddress
}
Add-LabRecordIfMissing -Zone $PartnerZone -Name '@' -Type MX -Create {
    Add-DnsServerResourceRecordMX -ZoneName $PartnerZone -Name '.' -MailExchange "mail.$PartnerZone" -Preference 10
}

# NS record for the in-zone name server, so the stub zone learns ns1.partner.example.org
$ns = Get-DnsServerResourceRecord -ZoneName $PartnerZone -RRType NS -Name '@' |
    Where-Object { $_.RecordData.NameServer -eq "ns1.$PartnerZone." }
if (-not $ns -and $PSCmdlet.ShouldProcess($PartnerZone, "Add NS ns1.$PartnerZone")) {
    Add-DnsServerResourceRecord -ZoneName $PartnerZone -Name '@' -NS -NameServer "ns1.$PartnerZone"
}

if ($PSCmdlet.ShouldProcess($PartnerZone, "Allow zone transfers to $($CorpDnsServer -join ', ') only and notify them")) {
    Set-DnsServerPrimaryZone -Name $PartnerZone -SecureSecondaries TransferToSecureServers `
        -SecondaryServers $CorpDnsServer -Notify NotifyServers -NotifyServers $CorpDnsServer
}

Get-DnsServerZone | Where-Object { -not $_.IsAutoCreated } |
    Select-Object ZoneName, ZoneType, IsDsIntegrated, ZoneFile, SecureSecondaries
