<#
.SYNOPSIS
    Corrects TS-WIN-003: returns a domain member to domain-hierarchy time sync.

.DESCRIPTION
    On a domain member: resets the Windows Time service to NT5DS (synchronise from
    the domain hierarchy), forces an immediate resync and purges cached Kerberos
    tickets. With -ConfigurePdcEmulator it instead configures the forest-root PDC
    emulator to use reliable external NTP sources (the only DC that should).

.PARAMETER ConfigurePdcEmulator
    Run the PDC emulator branch instead of the member branch.

.PARAMETER ExternalPeers
    NTP peers for the PDC emulator (lab: HQ-R1 loopback 10.0.0.1 acting as NTP server).

.EXAMPLE
    .\Repair-DomainTimeSync.ps1 -WhatIf
    .\Repair-DomainTimeSync.ps1 -ConfigurePdcEmulator -ExternalPeers 10.0.0.1 -WhatIf

.NOTES
    Static review; not executed on a lab host.
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [switch]$ConfigurePdcEmulator,
    [string[]]$ExternalPeers = @('10.0.0.1')
)

if ($ConfigurePdcEmulator) {
    $peerList = ($ExternalPeers | ForEach-Object { "$_,0x8" }) -join ' '
    if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, "PDC emulator: manual peers $peerList, reliable source")) {
        & w32tm.exe /config /manualpeerlist:"$peerList" /syncfromflags:manual /reliable:yes /update | Out-Null
        Restart-Service -Name w32time
    }
}
else {
    if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Member: sync from domain hierarchy (NT5DS)')) {
        & w32tm.exe /config /syncfromflags:domhier /update | Out-Null
        Restart-Service -Name w32time
        & w32tm.exe /resync /rediscover | Out-Null
        & klist.exe purge | Out-Null
    }
}

& w32tm.exe /query /source
$pdc = [System.DirectoryServices.ActiveDirectory.Domain]::GetComputerDomain().PdcRoleOwner.Name
& w32tm.exe /stripchart "/computer:$pdc" /samples:3 /dataonly
