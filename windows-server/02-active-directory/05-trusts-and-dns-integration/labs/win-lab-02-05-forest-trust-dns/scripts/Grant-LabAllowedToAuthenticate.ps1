<#
.SYNOPSIS
    Grants (or revokes) the 'Allowed to Authenticate' right on a computer object for a trusted group.

.DESCRIPTION
    Implements Task 4 of lab win-lab-02-05-forest-trust-dns. Required with selective
    authentication: partner principals can only authenticate to computers on which they
    hold this extended right. Run on DC01 as a Domain Admin of the resource forest.
    The partner group must be resolvable through the trust (e.g. LAB\GG-Partner-Engineers).
    Uses dsacls with the control-access right 'Allowed to Authenticate'.

.PARAMETER ComputerName
    Resource computer (sAMAccountName without $) in the local domain.

.PARAMETER Trustee
    Partner principal in DOMAIN\name form.

.PARAMETER Revoke
    Remove the trustee's ACEs from the computer object instead.

.EXAMPLE
    .\Grant-LabAllowedToAuthenticate.ps1 -ComputerName SRV01 -Trustee 'LAB\GG-Partner-Engineers' -WhatIf

.NOTES
    Lab: win-lab-02-05-forest-trust-dns. Validation status: static review.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidatePattern('^[A-Za-z0-9-]{1,15}$')]
    [string]$ComputerName = 'SRV01',

    [ValidatePattern('^[A-Za-z0-9-]+\\[A-Za-z0-9 _.-]+$')]
    [string]$Trustee = 'LAB\GG-Partner-Engineers',

    [switch]$Revoke
)

#Requires -Modules ActiveDirectory
$ErrorActionPreference = 'Stop'

$dn = (Get-ADComputer -Identity $ComputerName).DistinguishedName
if ($Revoke) {
    if ($PSCmdlet.ShouldProcess($dn, "Remove ACEs for $Trustee")) {
        & dsacls.exe $dn /R $Trustee | Out-Null
    }
}
elseif ($PSCmdlet.ShouldProcess($dn, "Grant 'Allowed to Authenticate' to $Trustee")) {
    & dsacls.exe $dn /G "${Trustee}:CA;Allowed to Authenticate" | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "dsacls failed (exit $LASTEXITCODE). Is $Trustee resolvable through the trust?" }
}

& dsacls.exe $dn | Select-String -Pattern ([regex]::Escape(($Trustee -split '\\')[1]))
