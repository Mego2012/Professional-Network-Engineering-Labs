<#
.SYNOPSIS
    Injects or removes a stale DNS A record for the KSC Linux Administration Server on DC01
    (lab fault for ksc-lab-01-03).

.DESCRIPTION
    -Mode Inject : replaces the A record of kscl01.corp.example.com (10.0.100.30) with the address
                   of a decommissioned server (10.0.100.31), as if a migration had left an old record.
    -Mode Restore: puts 10.0.100.30 back.
    Clients cache DNS answers; run 'Clear-DnsClientCache' on CL01 after each change.
    Supports -WhatIf / -Confirm. Run on DC01 with DNS Server management rights.

.EXAMPLE
    .\Invoke-KsclDnsFault.ps1 -Mode Inject -WhatIf

.NOTES
    Lab: ksc-lab-01-03-ksc-linux-deployment-fault-hunt. Validation status: static review.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateSet('Inject', 'Restore')]
    [string]$Mode,
    [string]$ZoneName = 'corp.example.com',
    [string]$HostName = 'kscl01',
    [string]$GoodAddress = '10.0.100.30',
    [string]$StaleAddress = '10.0.100.31'
)

$ErrorActionPreference = 'Stop'

$target = if ($Mode -eq 'Inject') { $StaleAddress } else { $GoodAddress }
$current = Get-DnsServerResourceRecord -ZoneName $ZoneName -Name $HostName -RRType A -ErrorAction SilentlyContinue

if ($PSCmdlet.ShouldProcess("$HostName.$ZoneName", "Set A record to $target")) {
    if ($current) {
        $current | Remove-DnsServerResourceRecord -ZoneName $ZoneName -Force
    }
    Add-DnsServerResourceRecordA -ZoneName $ZoneName -Name $HostName -IPv4Address $target
    Write-Output "$HostName.$ZoneName now resolves to $target on this DNS server."
}
