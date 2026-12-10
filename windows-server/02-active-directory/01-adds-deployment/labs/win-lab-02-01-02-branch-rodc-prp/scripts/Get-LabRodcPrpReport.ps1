<#
.SYNOPSIS
    Reports and optionally manages the Password Replication Policy (PRP) of an RODC.

.DESCRIPTION
    Implements Tasks 6-7 of lab win-lab-02-01-02-branch-rodc-prp. Read-only by default; returns one object per
    account in each category:
      Allowed / Denied        : msDS-RevealOnDemandGroup / msDS-NeverRevealGroup
      Revealed                : accounts whose secrets are currently cached on the RODC
      AuthenticatedToRodc     : accounts that authenticated through the RODC (candidates to allow, or evidence after theft)
    With -Prepopulate, pushes the passwords of the given users/computers to the RODC with repadmin /rodcpwdrepl
    (only accounts allowed by the PRP can be prepopulated).

.PARAMETER RodcName
    RODC name. Default BR2-RODC01.

.PARAMETER HubDC
    Writable DC used as source for prepopulation. Default DC01.

.PARAMETER Prepopulate
    sAMAccountNames (users or computers ending in '$') whose passwords should be cached now.

.EXAMPLE
    .\Get-LabRodcPrpReport.ps1 | Format-Table -AutoSize

.EXAMPLE
    .\Get-LabRodcPrpReport.ps1 -Prepopulate br2user1, 'BR2-CL01$' -WhatIf

.NOTES
    Lab: win-lab-02-01-02-branch-rodc-prp. Validation status: static review - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateNotNullOrEmpty()]
    [string]$RodcName = 'BR2-RODC01',

    [ValidateNotNullOrEmpty()]
    [string]$HubDC = 'DC01',

    [string[]]$Prepopulate
)

$ErrorActionPreference = 'Stop'
Import-Module ActiveDirectory

foreach ($sam in $Prepopulate) {
    $obj = Get-ADObject -Filter "sAMAccountName -eq '$sam'"
    if (-not $obj) { Write-Warning "$sam not found"; continue }
    if ($PSCmdlet.ShouldProcess($obj.DistinguishedName, "repadmin /rodcpwdrepl $RodcName $HubDC")) {
        & repadmin.exe /rodcpwdrepl $RodcName $HubDC $obj.DistinguishedName
    }
}

$out = [System.Collections.Generic.List[object]]::new()
foreach ($kind in 'Allowed', 'Denied') {
    $p = @{ Identity = $RodcName; $kind = $true }
    foreach ($a in Get-ADDomainControllerPasswordReplicationPolicy @p) {
        $out.Add([pscustomobject]@{ Category = $kind; Name = $a.Name; Class = $a.ObjectClass })
    }
}
foreach ($kind in 'RevealedAccounts', 'AuthenticatedAccounts') {
    $p = @{ Identity = $RodcName; $kind = $true }
    foreach ($a in Get-ADDomainControllerPasswordReplicationPolicyUsage @p) {
        $out.Add([pscustomobject]@{ Category = ($kind -replace 'Accounts$', ''); Name = $a.Name; Class = $a.ObjectClass })
    }
}
$out
