<#
.SYNOPSIS
    Moves the PDC emulator role between DC01 (HQ) and AZ-DC1 (Azure) and keeps the domain time hierarchy correct.

.DESCRIPTION
    Implements Tasks 7 and 8 of lab win-lab-06-01-02-hq-to-azure-dc-extension.
      - Shows all five FSMO role holders.
      - Transfers the PDC emulator (graceful transfer, never seizure while the holder is online) to -TargetDc.
      - Configures the NEW PDC emulator as the reliable time source with an external NTP peer list and
        disables the VM IC time provider on it, so it does not follow the host clock.
      - Configures the OLD holder to follow the domain hierarchy (NT5DS).
    Run on a management host or a DC with the ActiveDirectory module, as a Domain Admin.

.PARAMETER TargetDc
    DC that receives the PDC emulator role. AZ-DC1 for the maintenance window, DC01 to move it back.

.PARAMETER NtpPeers
    External NTP peers for the forest-root PDC emulator. Default time.windows.com,0x8.

.EXAMPLE
    .\Move-LabPdcRole.ps1 -TargetDc AZ-DC1 -WhatIf

.NOTES
    Lab: win-lab-06-01-02-hq-to-azure-dc-extension. Validation status: static review - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateSet('DC01', 'AZ-DC1')]
    [string]$TargetDc,

    [ValidateNotNullOrEmpty()]
    [string]$NtpPeers = 'time.windows.com,0x8'
)

$ErrorActionPreference = 'Stop'
Import-Module ActiveDirectory

function Get-FsmoHolder {
    $d = Get-ADDomain; $f = Get-ADForest
    [pscustomobject]@{
        SchemaMaster = $f.SchemaMaster; DomainNamingMaster = $f.DomainNamingMaster
        PDCEmulator = $d.PDCEmulator; RIDMaster = $d.RIDMaster; InfrastructureMaster = $d.InfrastructureMaster
    }
}

$before = Get-FsmoHolder
$before | Format-List
$oldPdc = $before.PDCEmulator.Split('.')[0]
if ($oldPdc -eq $TargetDc) { Write-Output "$TargetDc already holds the PDC emulator role."; return }

if ($PSCmdlet.ShouldProcess($TargetDc, "Transfer PDC emulator from $oldPdc")) {
    Move-ADDirectoryServerOperationMasterRole -Identity $TargetDc -OperationMasterRole PDCEmulator -Confirm:$false
}

$newPdcScript = {
    param($Peers)
    $vmic = 'HKLM:\SYSTEM\CurrentControlSet\Services\W32Time\TimeProviders\VMICTimeProvider'
    if (Test-Path $vmic) { Set-ItemProperty -Path $vmic -Name Enabled -Value 0 }
    & w32tm.exe /config /manualpeerlist:$Peers /syncfromflags:manual /reliable:yes /update | Out-Null
    Restart-Service w32time
    & w32tm.exe /resync /rediscover | Out-Null
}
$oldPdcScript = {
    $vmic = 'HKLM:\SYSTEM\CurrentControlSet\Services\W32Time\TimeProviders\VMICTimeProvider'
    if (Test-Path $vmic) { Set-ItemProperty -Path $vmic -Name Enabled -Value 0 }
    & w32tm.exe /config /syncfromflags:domhier /reliable:no /update | Out-Null
    Restart-Service w32time
    & w32tm.exe /resync /rediscover | Out-Null
}

if ($PSCmdlet.ShouldProcess($TargetDc, "Set reliable time source with peers $NtpPeers")) {
    Invoke-Command -ComputerName $TargetDc -ScriptBlock $newPdcScript -ArgumentList $NtpPeers
}
if ($PSCmdlet.ShouldProcess($oldPdc, 'Follow domain hierarchy (NT5DS)')) {
    Invoke-Command -ComputerName $oldPdc -ScriptBlock $oldPdcScript
}

Get-FsmoHolder | Format-List
foreach ($dc in $TargetDc, $oldPdc) {
    [pscustomobject]@{ DC = $dc; Source = (Invoke-Command -ComputerName $dc -ScriptBlock { (& w32tm.exe /query /source | Out-String).Trim() }) }
}
