#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Injects the configuration faults of lab 03-02-03 (answer key - read after the exercise).

.DESCRIPTION
    -Fault ReservationDrift (run on SRV-DHCP01): moves reservation PRN-FLOOR1 from 10.0.10.60 to 10.0.10.61
        on this server only, without failover replication.
    -Fault TimeSkew (run on SRV-DHCP02): stops W32Time and moves the local clock forward by -SkewMinutes.

.PARAMETER Fault
    ReservationDrift or TimeSkew.

.PARAMETER SkewMinutes
    Clock offset for TimeSkew (default 5).

.EXAMPLE
    .\Invoke-DhcpFailoverFault.ps1 -Fault TimeSkew -WhatIf

.NOTES
    Lab: win-lab-03-02-03-dhcp-failover-recovery-rogue. Static review only - not executed on an emulator.
    Reset: README section 11 fixes, or revert checkpoint pre-lab-03-02-03.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory)]
    [ValidateSet('ReservationDrift', 'TimeSkew')]
    [string]$Fault,

    [ValidateRange(2, 60)]
    [int]$SkewMinutes = 5
)

$ErrorActionPreference = 'Stop'

switch ($Fault) {
    'ReservationDrift' {
        Import-Module DhcpServer
        $old = Get-DhcpServerv4Reservation -ScopeId 10.0.10.0 | Where-Object IPAddress -eq '10.0.10.60'
        if (-not $old) { throw 'Reservation 10.0.10.60 (PRN-FLOOR1) not found - complete lab 03-02 first.' }
        if ($PSCmdlet.ShouldProcess('PRN-FLOOR1', 'Move reservation to 10.0.10.61 on this partner only')) {
            Remove-DhcpServerv4Reservation -ScopeId 10.0.10.0 -ClientId $old.ClientId
            Add-DhcpServerv4Reservation -ScopeId 10.0.10.0 -IPAddress 10.0.10.61 -ClientId $old.ClientId `
                -Name 'PRN-FLOOR1-NEW' -Description 'moved without failover replication'
        }
    }
    'TimeSkew' {
        if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, "Stop W32Time and move the clock +$SkewMinutes min")) {
            Stop-Service -Name W32Time -Force
            Set-Date -Adjust ([timespan]::FromMinutes($SkewMinutes)) | Out-Null
        }
    }
}
