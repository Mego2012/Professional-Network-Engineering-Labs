#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Injects the lab 03-01-03 faults that belong to the local machine. ANSWER KEY - do not read before the hunt.

.DESCRIPTION
    Faults and where they apply:
      StaleRecord      DC01       static A app01 -> 10.0.100.71 next to the correct record
      ScavengeServer   DC01       zone aging restricted to retired DC 10.0.100.19; server scavenging off
      ForwarderLoop    DC01       forwarder 10.0.100.12, no root hints
                       SRV-DNS01  forwarder 10.0.100.10, no root hints
      DnssecRollover   SRV-DNS01  unsign + re-sign secure.example.net (new keys, old trust anchor on DCs)
      LocalForwarder   DC01       partner.example.org recreated as a non-replicated conditional forwarder
      NrptRedirect     CL01       NRPT rule sends .corp.example.com to 10.0.100.99
    -Fault All applies every fault valid for this computer name.

.PARAMETER Fault
    One fault name or All.

.EXAMPLE
    .\Invoke-DnsHuntFault.ps1 -Fault All -WhatIf

.NOTES
    Lab: win-lab-03-01-03-dns-resolution-failure-hunt. Static review only - not executed on an emulator.
    Reset: revert the pre-lab-03-01-03 checkpoints or apply the fixes in README section 11.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory)]
    [ValidateSet('All', 'StaleRecord', 'ScavengeServer', 'ForwarderLoop', 'DnssecRollover', 'LocalForwarder', 'NrptRedirect')]
    [string]$Fault
)

$ErrorActionPreference = 'Stop'
$me = $env:COMPUTERNAME.ToUpperInvariant()
$map = @{
    StaleRecord    = @('DC01')
    ScavengeServer = @('DC01')
    ForwarderLoop  = @('DC01', 'SRV-DNS01')
    DnssecRollover = @('SRV-DNS01')
    LocalForwarder = @('DC01')
    NrptRedirect   = @('CL01')
}
$selected = if ($Fault -eq 'All') { $map.Keys } else { @($Fault) }
$selected = $selected | Where-Object { $map[$_] -contains $me }
if (-not $selected) { Write-Warning "No selected fault applies to $me."; return }

foreach ($f in $selected) {
    if (-not $PSCmdlet.ShouldProcess($me, "Inject fault $f")) { continue }
    switch ($f) {
        'StaleRecord' {
            Add-DnsServerResourceRecordA -ZoneName 'corp.example.com' -Name 'app01' -IPv4Address '10.0.100.71'
        }
        'ScavengeServer' {
            Set-DnsServerZoneAging -Name 'corp.example.com' -ScavengeServers '10.0.100.19'
            Set-DnsServerScavenging -ScavengingState $false
        }
        'ForwarderLoop' {
            $target = if ($me -eq 'DC01') { '10.0.100.12' } else { '10.0.100.10' }
            Set-DnsServerForwarder -IPAddress $target -UseRootHint $false -Timeout 3
        }
        'DnssecRollover' {
            Invoke-DnsServerZoneUnsign -ZoneName 'secure.example.net' -Force
            Invoke-DnsServerZoneSign -ZoneName 'secure.example.net' -SignWithDefault -Force
        }
        'LocalForwarder' {
            Remove-DnsServerZone -Name 'partner.example.org' -Force
            Add-DnsServerConditionalForwarderZone -Name 'partner.example.org' -MasterServers '10.0.100.12'
        }
        'NrptRedirect' {
            Add-DnsClientNrptRule -Namespace '.corp.example.com' -NameServers '10.0.100.99' -Comment 'DA-legacy'
            Clear-DnsClientCache
        }
    }
    Write-Output "Injected $f on $me"
}
