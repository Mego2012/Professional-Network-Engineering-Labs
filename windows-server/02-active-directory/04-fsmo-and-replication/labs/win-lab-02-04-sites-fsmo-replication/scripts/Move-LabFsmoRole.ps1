<#
.SYNOPSIS
    Transfers (or, with -Seize, seizes) FSMO roles to a target domain controller.

.DESCRIPTION
    Implements Tasks 4-5 of lab win-lab-02-04-sites-fsmo-replication. Run as an
    Enterprise Admin (schema/naming roles) or Domain Admin (domain roles).
      * Default: graceful TRANSFER - the current holder must be online.
      * -Seize: adds -Force to Move-ADDirectoryServerOperationMasterRole, which tries a
        transfer and seizes if the holder does not answer. Use ONLY when the current
        holder is permanently lost; it must never return with its old database.
    Before a seize the script syncs the target from all partners (repadmin /syncall)
    to minimise lost changes. If the target becomes PDC emulator, a reminder is
    printed to configure its external time source (Set-LabPdcTimeSource.ps1).

.PARAMETER TargetDC
    Domain controller that receives the roles.

.PARAMETER Role
    One or more of PDCEmulator, RIDMaster, InfrastructureMaster, SchemaMaster, DomainNamingMaster.

.PARAMETER Seize
    Seize instead of transfer (holder offline permanently).

.EXAMPLE
    .\Move-LabFsmoRole.ps1 -TargetDC DC02 -Role PDCEmulator, RIDMaster -WhatIf

.EXAMPLE
    .\Move-LabFsmoRole.ps1 -TargetDC DC02 -Role SchemaMaster, DomainNamingMaster -Seize

.NOTES
    Lab: win-lab-02-04-sites-fsmo-replication. Validation status: static review.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^[A-Za-z0-9-]{1,15}$')]
    [string]$TargetDC,

    [Parameter(Mandatory)]
    [ValidateSet('PDCEmulator', 'RIDMaster', 'InfrastructureMaster', 'SchemaMaster', 'DomainNamingMaster')]
    [string[]]$Role,

    [switch]$Seize
)

#Requires -Modules ActiveDirectory
$ErrorActionPreference = 'Stop'

function Get-LabFsmoHolder {
    $d = Get-ADDomain
    $f = Get-ADForest
    [ordered]@{
        PDCEmulator          = $d.PDCEmulator
        RIDMaster            = $d.RIDMaster
        InfrastructureMaster = $d.InfrastructureMaster
        SchemaMaster         = $f.SchemaMaster
        DomainNamingMaster   = $f.DomainNamingMaster
    }
}

$target = Get-ADDomainController -Identity $TargetDC
if ($target.IsReadOnly) { throw "$TargetDC is an RODC and cannot hold FSMO roles." }

$before = Get-LabFsmoHolder
$toMove = $Role | Where-Object { $before[$_] -ne $target.HostName }
if (-not $toMove) {
    Write-Output "$TargetDC already holds: $($Role -join ', ')"
}
else {
    $verb = if ($Seize) { 'SEIZE' } else { 'Transfer' }
    if ($Seize -and $PSCmdlet.ShouldProcess($TargetDC, 'repadmin /syncall /AdeP before seizure')) {
        & repadmin.exe /syncall $target.HostName /AdeP | Out-Null
    }
    if ($PSCmdlet.ShouldProcess($TargetDC, "$verb $($toMove -join ', ')")) {
        Move-ADDirectoryServerOperationMasterRole -Identity $TargetDC -OperationMasterRole $toMove -Force:$Seize -Confirm:$false
    }
}

$after = Get-LabFsmoHolder
foreach ($k in $after.Keys) {
    [pscustomobject]@{ Role = $k; Before = $before[$k]; After = $after[$k] }
}
if ($toMove -contains 'PDCEmulator') {
    Write-Warning "New PDC emulator: configure its external NTP source (Set-LabPdcTimeSource.ps1) and reset the old holder to domhier."
}
