<#
.SYNOPSIS
    Creates the AD sites, subnets and site links that mirror the Cisco WAN
    (project 08-active-directory-enterprise-deployment).

.DESCRIPTION
    Sites:      HQ, BR1, BR2 (Default-First-Site-Name is renamed to HQ).
    Subnets:    10.0.0.0/16 + 10.255.0.0/16 -> HQ, 10.1.0.0/16 -> BR1, 10.2.0.0/16 -> BR2.
    Site links: SL-HQ-BR1 cost 100, replication every 15 min   (100 Mb/s circuit)
                SL-HQ-BR2 cost 200, replication every 60 min   (20 Mb/s circuit, shaped)
                DEFAULTIPSITELINK is removed so no unintended path remains.
    Site link costs follow the OSPF design: the cheaper/faster circuit gets the lower cost,
    so the KCC and DC locator make the same choice the routers do.
    Change notification is enabled on SL-HQ-BR1 (options bit 1) for near-intra-site latency.

    Run on DC01 (or a Tier 0 PAW with RSAT) after DC01 and DC02 exist and before DC03/RODC01
    are promoted, so they land in the right site.

    Static review only - not executed on an emulator.

.EXAMPLE
    .\New-AdSiteTopology.ps1 -WhatIf

.EXAMPLE
    .\New-AdSiteTopology.ps1 -Verbose
#>
#Requires -Version 5.1
#Requires -Modules ActiveDirectory
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [ValidateNotNullOrEmpty()][string]$HubSite = 'HQ'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# 1. Rename the default site to HQ
$default = Get-ADReplicationSite -Filter "Name -eq 'Default-First-Site-Name'" -ErrorAction SilentlyContinue
if ($default -and $PSCmdlet.ShouldProcess('Default-First-Site-Name', "Rename to $HubSite")) {
    Rename-ADObject -Identity $default.DistinguishedName -NewName $HubSite
}

# 2. Sites
$sites = @{ 'HQ' = 'Head office - DC01, DC02'; 'BR1' = 'Branch 1 - DC03 (writable)'; 'BR2' = 'Branch 2 - RODC01 (read-only)' }
foreach ($name in $sites.Keys) {
    if (-not (Get-ADReplicationSite -Filter "Name -eq '$name'" -ErrorAction SilentlyContinue) -and
        $PSCmdlet.ShouldProcess($name, 'Create AD site')) {
        New-ADReplicationSite -Name $name -Description $sites[$name]
    }
}

# 3. Subnets
$subnets = [ordered]@{
    '10.0.0.0/16'   = 'HQ'
    '10.255.0.0/16' = 'HQ'
    '10.1.0.0/16'   = 'BR1'
    '10.2.0.0/16'   = 'BR2'
}
foreach ($subnet in $subnets.Keys) {
    if (-not (Get-ADReplicationSubnet -Filter "Name -eq '$subnet'" -ErrorAction SilentlyContinue) -and
        $PSCmdlet.ShouldProcess($subnet, "Create subnet in site $($subnets[$subnet])")) {
        New-ADReplicationSubnet -Name $subnet -Site $subnets[$subnet] -Location "CORP/$($subnets[$subnet])"
    }
}

# 4. Site links
$links = @(
    @{ Name = 'SL-HQ-BR1'; Sites = @('HQ', 'BR1'); Cost = 100; Interval = 15; Notify = $true },
    @{ Name = 'SL-HQ-BR2'; Sites = @('HQ', 'BR2'); Cost = 200; Interval = 60; Notify = $false }
)
foreach ($l in $links) {
    if (-not (Get-ADReplicationSiteLink -Filter "Name -eq '$($l.Name)'" -ErrorAction SilentlyContinue) -and
        $PSCmdlet.ShouldProcess($l.Name, "Create site link cost $($l.Cost) every $($l.Interval) min")) {
        New-ADReplicationSiteLink -Name $l.Name -SitesIncluded $l.Sites -Cost $l.Cost `
            -ReplicationFrequencyInMinutes $l.Interval -InterSiteTransportProtocol IP
    }
    if ($l.Notify -and $PSCmdlet.ShouldProcess($l.Name, 'Enable change notification (options=1)')) {
        Set-ADReplicationSiteLink -Identity $l.Name -Replace @{ options = 1 }
    }
}

$defaultLink = Get-ADReplicationSiteLink -Filter "Name -eq 'DEFAULTIPSITELINK'" -ErrorAction SilentlyContinue
if ($defaultLink -and $PSCmdlet.ShouldProcess('DEFAULTIPSITELINK', 'Remove')) {
    Remove-ADReplicationSiteLink -Identity 'DEFAULTIPSITELINK' -Confirm:$false
}

# 5. Report
Get-ADReplicationSite -Filter * | Select-Object Name, Description | Format-Table -AutoSize | Out-String | Write-Output
Get-ADReplicationSubnet -Filter * | Select-Object Name, Site | Format-Table -AutoSize | Out-String | Write-Output
Get-ADReplicationSiteLink -Filter * | Select-Object Name, Cost, ReplicationFrequencyInMinutes, SitesIncluded |
    Format-Table -AutoSize | Out-String | Write-Output
