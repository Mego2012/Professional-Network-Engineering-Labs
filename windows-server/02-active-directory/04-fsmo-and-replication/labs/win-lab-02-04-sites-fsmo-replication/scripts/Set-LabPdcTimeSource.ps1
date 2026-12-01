<#
.SYNOPSIS
    Configures the Windows Time hierarchy: external NTP on the PDC emulator, domhier elsewhere.

.DESCRIPTION
    Implements Task 6 of lab win-lab-02-04-sites-fsmo-replication. Run on the DC that
    currently holds the PDC emulator role (forest root) with -Role Pdc, and on any other
    DC (for example a former PDC) with -Role DomainMember.
      Pdc:          w32tm /config /manualpeerlist:"<peers>" /syncfromflags:manual /reliable:yes /update
      DomainMember: w32tm /config /syncfromflags:domhier /reliable:no /update
    Then restarts W32Time and forces a resync. The script refuses -Role Pdc on a DC
    that is not the PDC emulator.

.PARAMETER Role
    Pdc or DomainMember.

.PARAMETER NtpPeer
    External NTP peers for the PDC (lab: 10.0.100.1, the RTR01/host gateway).

.EXAMPLE
    .\Set-LabPdcTimeSource.ps1 -Role Pdc -WhatIf

.EXAMPLE
    .\Set-LabPdcTimeSource.ps1 -Role DomainMember

.NOTES
    Lab: win-lab-02-04-sites-fsmo-replication. Validation status: static review.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateSet('Pdc', 'DomainMember')]
    [string]$Role,

    [ValidateNotNullOrEmpty()]
    [string[]]$NtpPeer = @('10.0.100.1')
)

#Requires -Modules ActiveDirectory
$ErrorActionPreference = 'Stop'

$pdc = (Get-ADDomain).PDCEmulator
$me = "$env:COMPUTERNAME.$((Get-ADDomain).DNSRoot)"
if ($Role -eq 'Pdc' -and $pdc -ne $me) {
    throw "This DC ($me) is not the PDC emulator ($pdc). Run -Role Pdc on $pdc."
}

if ($Role -eq 'Pdc') {
    $peers = ($NtpPeer | ForEach-Object { "$_,0x8" }) -join ' '
    $arguments = @('/config', "/manualpeerlist:$peers", '/syncfromflags:manual', '/reliable:yes', '/update')
}
else {
    $arguments = @('/config', '/syncfromflags:domhier', '/reliable:no', '/update')
}

if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, "w32tm $($arguments -join ' ')")) {
    & w32tm.exe @arguments | Out-Null
    Restart-Service -Name W32Time
    & w32tm.exe /resync /rediscover | Out-Null
}

& w32tm.exe /query /source
& w32tm.exe /query /status | Select-String -Pattern 'Stratum|Source|Last Successful'
