#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Healthy baseline for lab 03-02-05 on DHCP01: scope USERS with exclusion, server- and scope-level options,
    reservation for CL01, conflict detection and an empty (disabled) link-layer filter.

.EXAMPLE
    .\New-DhcpScopeHuntBaseline.ps1 -Cl01Mac '00-15-5D-00-64-32' -WhatIf

.NOTES
    Lab: win-lab-03-02-05-dhcp-scope-fault-hunt. Static review only - not executed by the authors.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][ValidatePattern('^([0-9A-Fa-f]{2}-){5}[0-9A-Fa-f]{2}$')][string]$Cl01Mac
)

$ErrorActionPreference = 'Stop'
$scope = '10.0.100.0'
if (-not $PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Rebuild scope USERS')) { return }

if (Get-DhcpServerv4Scope -ScopeId $scope -ErrorAction SilentlyContinue) { Remove-DhcpServerv4Scope -ScopeId $scope -Force }
Get-DhcpServerv4Policy -ErrorAction SilentlyContinue | Where-Object Name -like 'LAB-*' | Remove-DhcpServerv4Policy -ErrorAction SilentlyContinue

Set-DhcpServerv4OptionValue -DnsServer 10.0.100.10 -DnsDomain corp.example.com -Router 10.0.100.1
Add-DhcpServerv4Scope -Name USERS -StartRange 10.0.100.100 -EndRange 10.0.100.199 -SubnetMask 255.255.255.0 -LeaseDuration 08:00:00 -State Active
Add-DhcpServerv4ExclusionRange -ScopeId $scope -StartRange 10.0.100.100 -EndRange 10.0.100.109
Add-DhcpServerv4Reservation -ScopeId $scope -IPAddress 10.0.100.120 -ClientId $Cl01Mac -Name CL01 -Description 'Admin workstation'
Set-DhcpServerSetting -ConflictDetectionAttempts 1
Set-DhcpServerv4FilterList -Allow $false -Deny $false

Get-DhcpServerv4Scope | Format-Table ScopeId, Name, StartRange, EndRange, LeaseDuration, State
Get-DhcpServerv4ScopeStatistics -ScopeId $scope | Format-Table ScopeId, Free, InUse, Reserved, PercentageInUse
