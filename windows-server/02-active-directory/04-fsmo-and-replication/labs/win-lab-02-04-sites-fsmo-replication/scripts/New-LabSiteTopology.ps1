<#
.SYNOPSIS
    Builds the HQ/BR1 site topology: sites, subnets, site link and DC placement.

.DESCRIPTION
    Implements Task 2 of lab win-lab-02-04-sites-fsmo-replication. Run on DC01 as an
    Enterprise Admin BEFORE promoting BR1-DC01 (so it is placed in BR1 automatically
    from its IP), or afterwards with -MoveServer. The script:
      1. Renames Default-First-Site-Name to HQ (keeps its GUID and existing DCs).
      2. Creates site BR1.
      3. Creates subnets 10.0.100.0/24 -> HQ and 10.1.100.0/24 -> BR1.
      4. Creates site link HQ-BR1 (cost 100, 15-minute interval, IP transport) and
         removes HQ/BR1 from DEFAULTIPSITELINK so only the explicit link is used.
      5. Optionally moves the named DC to BR1 (Move-ADDirectoryServer).

.PARAMETER HubSite
    Name for the hub site (renamed from Default-First-Site-Name).

.PARAMETER BranchSite
    Name of the branch site.

.PARAMETER HubSubnet
    Hub subnet in CIDR notation.

.PARAMETER BranchSubnet
    Branch subnet in CIDR notation.

.PARAMETER ReplicationInterval
    Site link replication interval in minutes (15-10080).

.PARAMETER MoveServer
    DC to move into the branch site (e.g. BR1-DC01).

.EXAMPLE
    .\New-LabSiteTopology.ps1 -WhatIf

.EXAMPLE
    .\New-LabSiteTopology.ps1 -MoveServer BR1-DC01

.NOTES
    Lab: win-lab-02-04-sites-fsmo-replication. Validation status: static review.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidatePattern('^[A-Za-z0-9-]{2,63}$')]
    [string]$HubSite = 'HQ',

    [ValidatePattern('^[A-Za-z0-9-]{2,63}$')]
    [string]$BranchSite = 'BR1',

    [ValidatePattern('^\d{1,3}(\.\d{1,3}){3}/\d{1,2}$')]
    [string]$HubSubnet = '10.0.100.0/24',

    [ValidatePattern('^\d{1,3}(\.\d{1,3}){3}/\d{1,2}$')]
    [string]$BranchSubnet = '10.1.100.0/24',

    [ValidateRange(15, 10080)]
    [int]$ReplicationInterval = 15,

    [ValidatePattern('^[A-Za-z0-9-]{1,15}$')]
    [string]$MoveServer
)

#Requires -Modules ActiveDirectory
$ErrorActionPreference = 'Stop'

$default = Get-ADReplicationSite -Filter "Name -eq 'Default-First-Site-Name'"
if ($default -and $PSCmdlet.ShouldProcess('Default-First-Site-Name', "Rename to $HubSite")) {
    Rename-ADObject -Identity $default.DistinguishedName -NewName $HubSite
}

if (-not (Get-ADReplicationSite -Filter "Name -eq '$BranchSite'") -and $PSCmdlet.ShouldProcess($BranchSite, 'Create site')) {
    New-ADReplicationSite -Name $BranchSite -Description 'Branch office 1'
}

foreach ($pair in @(@($HubSubnet, $HubSite), @($BranchSubnet, $BranchSite))) {
    $existing = Get-ADReplicationSubnet -Filter "Name -eq '$($pair[0])'"
    if (-not $existing) {
        if ($PSCmdlet.ShouldProcess($pair[0], "Create subnet in site $($pair[1])")) {
            New-ADReplicationSubnet -Name $pair[0] -Site $pair[1]
        }
    }
    elseif ($existing.Site -notlike "CN=$($pair[1]),*" -and $PSCmdlet.ShouldProcess($pair[0], "Re-map to site $($pair[1])")) {
        Set-ADReplicationSubnet -Identity $pair[0] -Site $pair[1]
    }
}

$linkName = "$HubSite-$BranchSite"
if (-not (Get-ADReplicationSiteLink -Filter "Name -eq '$linkName'")) {
    if ($PSCmdlet.ShouldProcess($linkName, "Create site link cost 100, every $ReplicationInterval min")) {
        New-ADReplicationSiteLink -Name $linkName -SitesIncluded $HubSite, $BranchSite -Cost 100 `
            -ReplicationFrequencyInMinutes $ReplicationInterval -InterSiteTransportProtocol IP
    }
}

$defaultLink = Get-ADReplicationSiteLink -Filter "Name -eq 'DEFAULTIPSITELINK'" -ErrorAction SilentlyContinue
if ($defaultLink -and $PSCmdlet.ShouldProcess('DEFAULTIPSITELINK', "Remove $HubSite and $BranchSite")) {
    Set-ADReplicationSiteLink -Identity DEFAULTIPSITELINK -SitesIncluded @{ Remove = $HubSite, $BranchSite } -ErrorAction SilentlyContinue
}

if ($MoveServer) {
    $dc = Get-ADDomainController -Identity $MoveServer
    if ($dc.Site -ne $BranchSite -and $PSCmdlet.ShouldProcess($MoveServer, "Move to site $BranchSite")) {
        Move-ADDirectoryServer -Identity $MoveServer -Site $BranchSite
    }
}

Get-ADReplicationSubnet -Filter * | Select-Object Name, @{ Name = 'Site'; Expression = { ($_.Site -split ',')[0] -replace '^CN=' } }
Get-ADReplicationSiteLink -Filter * | Select-Object Name, Cost, ReplicationFrequencyInMinutes,
    @{ Name = 'Sites'; Expression = { ($_.SitesIncluded | ForEach-Object { ($_ -split ',')[0] -replace '^CN=' }) -join ',' } }
