<#
.SYNOPSIS
    Reproduces TS-WIN-003: detaches a member server from domain time and skews its clock.

.DESCRIPTION
    Lab-only fault injection on a domain member (SRV-APP01):
      1. Configures the Windows Time service to use a manual NTP peer that does not
         exist in the lab (time.unreachable.example.net), so it never synchronises.
      2. Moves the local clock forward by the given number of minutes, beyond the
         default Kerberos tolerance of 5 minutes.
    Kerberos requests from this host then fail with KRB_AP_ERR_SKEW
    (event 4771, failure code 0x25 on the DC).

.PARAMETER SkewMinutes
    Minutes to add to the local clock (default 9).

.PARAMETER BogusPeer
    NTP peer name that will not resolve in the lab.

.EXAMPLE
    .\Set-LabTimeSkewFault.ps1 -WhatIf

.NOTES
    Isolated lab only. Hyper-V time synchronisation integration service must be
    disabled on the VM, otherwise the host corrects the clock.
    Static review; not executed on a lab host.
#>
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param(
    [ValidateRange(6, 60)]
    [int]$SkewMinutes = 9,
    [string]$BogusPeer = 'time.unreachable.example.net'
)

if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, "Set w32time manual peer $BogusPeer")) {
    & w32tm.exe /config /manualpeerlist:"$BogusPeer,0x8" /syncfromflags:manual /update | Out-Null
    Restart-Service -Name w32time
}

if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, "Advance clock by $SkewMinutes minutes")) {
    Set-Date -Adjust (New-TimeSpan -Minutes $SkewMinutes) | Out-Null
    & klist.exe purge | Out-Null
    Write-Warning "Clock advanced by $SkewMinutes minutes; Kerberos tickets purged."
}
