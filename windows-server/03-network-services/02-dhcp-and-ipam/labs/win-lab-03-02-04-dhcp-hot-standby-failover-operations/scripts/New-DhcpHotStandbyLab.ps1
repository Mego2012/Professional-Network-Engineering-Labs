#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Builds the lab 03-02-04 baseline on DHCP01 (active): scope USERS 10.0.100.0/24, options, reservation and a
    hot-standby failover relationship with DHCP02 (standby, 10 % reserve, MCLT 1 h, automatic state switchover 30 min).

.DESCRIPTION
    The shared secret is prompted as a SecureString and is passed to Add-DhcpServerv4Failover only in memory.
    Both servers must be domain members, have the DHCP role and be authorized in AD. Idempotent for the scope; an
    existing relationship with the same name is left unchanged.

.EXAMPLE
    .\New-DhcpHotStandbyLab.ps1 -WhatIf

.NOTES
    Lab: win-lab-03-02-04-dhcp-hot-standby-failover-operations. Static review only - not executed by the authors.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$Partner = 'DHCP02.corp.example.com',
    [string]$RelationshipName = 'HQ-HotStandby'
)

$ErrorActionPreference = 'Stop'
$scope = '10.0.100.0'

if (-not (Get-DhcpServerv4Scope -ScopeId $scope -ErrorAction SilentlyContinue) -and $PSCmdlet.ShouldProcess($scope, 'Create scope USERS')) {
    Add-DhcpServerv4Scope -Name USERS -StartRange 10.0.100.100 -EndRange 10.0.100.199 -SubnetMask 255.255.255.0 -LeaseDuration 08:00:00 -State Active
    Set-DhcpServerv4OptionValue -ScopeId $scope -Router 10.0.100.1 -DnsServer 10.0.100.10, 10.0.100.11 -DnsDomain corp.example.com
    Add-DhcpServerv4Reservation -ScopeId $scope -IPAddress 10.0.100.150 -ClientId '00-15-5D-00-64-96' -Name PRN-HQ01 -Description 'HQ printer'
}

if (-not (Get-DhcpServerv4Failover -Name $RelationshipName -ErrorAction SilentlyContinue) -and
    $PSCmdlet.ShouldProcess($RelationshipName, "Hot standby with $Partner")) {
    $sec = Read-Host -AsSecureString -Prompt 'Failover shared secret (same value is stored on both servers)'
    $plain = [System.Net.NetworkCredential]::new('', $sec).Password
    try {
        Add-DhcpServerv4Failover -Name $RelationshipName -PartnerServer $Partner -ScopeId $scope -ServerRole Active `
            -ReservePercent 10 -MaxClientLeadTime 01:00:00 -StateSwitchInterval 00:30:00 -AutoStateTransition $true -SharedSecret $plain
    } finally { $plain = $null }
}

Get-DhcpServerv4Failover | Format-List Name, PartnerServer, Mode, ServerRole, ReservePercent, MaxClientLeadTime, StateSwitchInterval, State, ScopeId
