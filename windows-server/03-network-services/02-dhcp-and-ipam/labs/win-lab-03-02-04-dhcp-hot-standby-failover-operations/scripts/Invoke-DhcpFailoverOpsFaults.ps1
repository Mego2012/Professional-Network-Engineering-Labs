#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Injects the four faults of lab 03-02-04. Run on DHCP01 as a domain admin. Do not read before solving the lab.

.EXAMPLE
    .\Invoke-DhcpFailoverOpsFaults.ps1 -WhatIf

.NOTES
    Lab: win-lab-03-02-04-dhcp-hot-standby-failover-operations. Lab-owned servers only. Static review only.
#>
[CmdletBinding(SupportsShouldProcess)]
param([string]$Partner = 'DHCP02')

$ErrorActionPreference = 'Stop'
$scope = '10.0.100.0'

if ($PSCmdlet.ShouldProcess('DHCP01 scope options', 'Fault 1')) {
    # Change on the active server only, no replication afterwards.
    Set-DhcpServerv4OptionValue -ScopeId $scope -DnsServer 10.0.100.10, 10.0.100.12
}
if ($PSCmdlet.ShouldProcess("$Partner reservation", 'Fault 2')) {
    Add-DhcpServerv4Reservation -ComputerName $Partner -ScopeId $scope -IPAddress 10.0.100.160 -ClientId '00-15-5D-00-64-A0' -Name CAM-HQ01
}
if ($PSCmdlet.ShouldProcess("$Partner clock", 'Fault 3')) {
    Invoke-Command -ComputerName $Partner -ScriptBlock {
        Stop-Service W32Time
        Set-Service W32Time -StartupType Disabled
        Set-Date -Date (Get-Date).AddMinutes(4) | Out-Null
    }
}
if ($PSCmdlet.ShouldProcess('DHCP01 service', 'Fault 4')) {
    Stop-Service DHCPServer
    Set-Service DHCPServer -StartupType Disabled
}
Write-Output 'Faults injected.'
