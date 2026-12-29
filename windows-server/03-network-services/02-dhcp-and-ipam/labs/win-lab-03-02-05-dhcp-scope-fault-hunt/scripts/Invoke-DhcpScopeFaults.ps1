#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Injects the six faults of lab 03-02-05 on DHCP01. Do not read before solving the lab.

.EXAMPLE
    .\Invoke-DhcpScopeFaults.ps1 -Cl01Mac '00-15-5D-00-64-32' -Cl02Mac '00-15-5D-00-64-33' -WhatIf

.NOTES
    Lab: win-lab-03-02-05-dhcp-scope-fault-hunt. Lab-owned server only. Static review only.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][string]$Cl01Mac,
    [Parameter(Mandatory)][string]$Cl02Mac
)

$ErrorActionPreference = 'Stop'
$scope = '10.0.100.0'

if ($PSCmdlet.ShouldProcess('exclusion', 'Fault 1')) {
    Remove-DhcpServerv4ExclusionRange -ScopeId $scope -StartRange 10.0.100.100 -EndRange 10.0.100.109
    Set-DhcpServerSetting -ConflictDetectionAttempts 0
}
if ($PSCmdlet.ShouldProcess('scope option 003', 'Fault 2')) {
    Set-DhcpServerv4OptionValue -ScopeId $scope -Router 10.0.100.254
}
if ($PSCmdlet.ShouldProcess('pool', 'Fault 3')) {
    Set-DhcpServerv4Scope -ScopeId $scope -LeaseDuration 30.00:00:00
    $i = 0
    foreach ($last in @(110..119) + @(121..199)) {
        $ip = "10.0.100.$last"
        if (Get-DhcpServerv4Lease -IPAddress $ip -ErrorAction SilentlyContinue) { continue }
        $i++
        Add-DhcpServerv4Lease -ScopeId $scope -IPAddress $ip -ClientId ('02-00-00-00-{0:X2}-{1:X2}' -f ($i -shr 8), ($i -band 255)) `
            -HostName "old-kiosk-$i" -LeaseExpiryTime (Get-Date).AddDays(30)
    }
}
if ($PSCmdlet.ShouldProcess('filters', 'Fault 4')) {
    Add-DhcpServerv4Filter -List Allow -MacAddress $Cl01Mac -Description 'Admin workstation' -ErrorAction SilentlyContinue
    Set-DhcpServerv4FilterList -Allow $true
}
if ($PSCmdlet.ShouldProcess('CL01 reservation', 'Fault 5')) {
    $r = Get-DhcpServerv4Reservation -ScopeId $scope | Where-Object Name -eq CL01
    Remove-DhcpServerv4Reservation -ScopeId $scope -ClientId $r.ClientId
    $bad = ($r.ClientId -replace '.$', '0')
    Add-DhcpServerv4Reservation -ScopeId $scope -IPAddress 10.0.100.120 -ClientId $bad -Name CL01 -Description 'Admin workstation'
}
if ($PSCmdlet.ShouldProcess('policy LAB-Windows', 'Fault 6')) {
    Add-DhcpServerv4Policy -Name LAB-Windows -ScopeId $scope -Condition OR -VendorClass EQ, 'Microsoft Windows 2000 Options' -ErrorAction SilentlyContinue
    Set-DhcpServerv4OptionValue -ScopeId $scope -PolicyName LAB-Windows -DnsDomain corp.example.org
}
Write-Output "Faults injected. CL02 MAC $Cl02Mac is deliberately not on the allow list."
