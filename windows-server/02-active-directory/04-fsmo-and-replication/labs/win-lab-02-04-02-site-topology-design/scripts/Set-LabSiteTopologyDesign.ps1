<#
.SYNOPSIS
    Applies the hub-and-spoke site topology design of lab win-lab-02-04-02-site-topology-design.

.DESCRIPTION
    Run on DC01 as an Enterprise Admin (sites live in the configuration partition). Idempotent:
      1. Site BR2 + subnet 10.2.100.0/24 (HQ and BR1 exist from lab 02-04)
      2. Site links: HQ-BR1 cost 100 / 15 min (change notification ON), HQ-BR2 cost 200 / 60 min with a
         schedule that only opens 18:00-07:00, BR1-BR2 cost 500 / 180 min (backup path)
      3. DEFAULTIPSITELINK: removed from all sites (or deleted with -RemoveDefaultLink)
      4. 'Bridge all site links' disabled on the IP transport (site link transitivity off), plus explicit
         site link bridge HQ-BRIDGE containing HQ-BR1 and HQ-BR2 to keep spoke-to-spoke paths via the hub
      5. Preferred bridgeheads: DC01 for HQ, BR1-DC01 for BR1, BR2-DC01 for BR2 (IP transport)
    Every change honours -WhatIf.

.PARAMETER RemoveDefaultLink
    Delete DEFAULTIPSITELINK instead of only emptying it.

.EXAMPLE
    .\Set-LabSiteTopologyDesign.ps1 -WhatIf

.NOTES
    Lab: win-lab-02-04-02-site-topology-design. Validation status: static review - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [switch]$RemoveDefaultLink
)

$ErrorActionPreference = 'Stop'
Import-Module ActiveDirectory
$config = (Get-ADRootDSE).configurationNamingContext
$ipTransport = "CN=IP,CN=Inter-Site Transports,CN=Sites,$config"

# 1. BR2
if (-not (Get-ADReplicationSite -Filter "Name -eq 'BR2'") -and $PSCmdlet.ShouldProcess('BR2', 'Create site and subnet 10.2.100.0/24')) {
    New-ADReplicationSite -Name BR2 -Description 'Branch office 2'
    New-ADReplicationSubnet -Name '10.2.100.0/24' -Site BR2 -Location 'Branch 2'
}

# 2. Site links
$links = @(
    @{ Name = 'HQ-BR1'; Sites = 'HQ', 'BR1'; Cost = 100; Freq = 15; Notify = $true; Night = $false }
    @{ Name = 'HQ-BR2'; Sites = 'HQ', 'BR2'; Cost = 200; Freq = 60; Notify = $false; Night = $true }
    @{ Name = 'BR1-BR2'; Sites = 'BR1', 'BR2'; Cost = 500; Freq = 180; Notify = $false; Night = $false }
)
foreach ($l in $links) {
    $existing = Get-ADReplicationSiteLink -Filter "Name -eq '$($l.Name)'" -ErrorAction SilentlyContinue
    if (-not $existing -and $PSCmdlet.ShouldProcess($l.Name, "Create site link cost $($l.Cost) every $($l.Freq) min")) {
        New-ADReplicationSiteLink -Name $l.Name -SitesIncluded $l.Sites -Cost $l.Cost -ReplicationFrequencyInMinutes $l.Freq -InterSiteTransportProtocol IP
    }
    elseif ($existing -and $PSCmdlet.ShouldProcess($l.Name, "Set cost $($l.Cost), every $($l.Freq) min")) {
        Set-ADReplicationSiteLink -Identity $l.Name -Cost $l.Cost -ReplicationFrequencyInMinutes $l.Freq
    }
    if ($l.Night -and $PSCmdlet.ShouldProcess($l.Name, 'Schedule: replication allowed 18:00-07:00 only')) {
        $s = New-Object -TypeName System.DirectoryServices.ActiveDirectory.ActiveDirectorySchedule
        $h = [System.DirectoryServices.ActiveDirectory.HourOfDay]
        $m = [System.DirectoryServices.ActiveDirectory.MinuteOfHour]
        $s.ResetSchedule()
        $s.SetDailySchedule($h::Eighteen, $m::Zero, $h::TwentyThree, $m::FortyFive)
        foreach ($day in [enum]::GetValues([System.DayOfWeek])) {
            $s.SetSchedule($day, $h::Zero, $m::Zero, $h::Six, $m::FortyFive)
        }
        Set-ADReplicationSiteLink -Identity $l.Name -ReplicationSchedule $s
    }
    $opt = if ($l.Notify) { 1 } else { 0 }       # options bit 0x1 = USE_NOTIFY (change notification)
    if ($PSCmdlet.ShouldProcess($l.Name, "Set options = $opt (change notification $($l.Notify))")) {
        Set-ADReplicationSiteLink -Identity $l.Name -Replace @{ options = $opt }
    }
}

# 3. DEFAULTIPSITELINK
$def = Get-ADReplicationSiteLink -Filter "Name -eq 'DEFAULTIPSITELINK'" -ErrorAction SilentlyContinue
if ($def -and $RemoveDefaultLink -and $PSCmdlet.ShouldProcess('DEFAULTIPSITELINK', 'Delete')) {
    Remove-ADReplicationSiteLink -Identity DEFAULTIPSITELINK -Confirm:$false
}

# 4. Transitivity
if ($PSCmdlet.ShouldProcess($ipTransport, 'Disable Bridge all site links (options |= 0x2)')) {
    $cur = [int](Get-ADObject -Identity $ipTransport -Properties options).options
    Set-ADObject -Identity $ipTransport -Replace @{ options = ($cur -bor 2) }
}
if (-not (Get-ADReplicationSiteLinkBridge -Filter "Name -eq 'HQ-BRIDGE'" -ErrorAction SilentlyContinue) -and
    $PSCmdlet.ShouldProcess('HQ-BRIDGE', 'Create site link bridge HQ-BR1 + HQ-BR2')) {
    New-ADReplicationSiteLinkBridge -Name HQ-BRIDGE -SiteLinksIncluded HQ-BR1, HQ-BR2 -InterSiteTransportProtocol IP
}

# 5. Preferred bridgeheads
foreach ($pair in @(@('DC01', 'HQ'), @('BR1-DC01', 'BR1'), @('BR2-DC01', 'BR2'))) {
    $srv = Get-ADObject -SearchBase "CN=Servers,CN=$($pair[1]),CN=Sites,$config" -Filter "objectClass -eq 'server' -and Name -eq '$($pair[0])'" -Properties bridgeheadTransportList
    if ($srv -and ($srv.bridgeheadTransportList -notcontains $ipTransport) -and
        $PSCmdlet.ShouldProcess($srv.DistinguishedName, 'Add as preferred IP bridgehead')) {
        Set-ADObject -Identity $srv -Add @{ bridgeheadTransportList = $ipTransport }
    }
}

Get-ADReplicationSiteLink -Filter * -Properties options |
    Select-Object Name, Cost, ReplicationFrequencyInMinutes, @{ n = 'Sites'; e = { ($_.SitesIncluded | ForEach-Object { ($_ -split ',')[0] -replace 'CN=' }) -join ',' } }, options
