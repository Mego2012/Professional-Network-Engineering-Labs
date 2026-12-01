<#
.SYNOPSIS
    Delegates password reset and account unlock on an OU to a group, using dsacls.

.DESCRIPTION
    Implements Task 4 of lab win-lab-02-02-ou-delegation-gmsa. Run on DC01 as a Domain
    Admin. Grants the trustee group, inherited to descendant user objects only (/I:S):
      CA;Reset Password;user    - extended right to reset (not change) passwords
      RPWP;pwdLastSet;user      - read/write pwdLastSet ("must change password at next logon")
      RPWP;lockoutTime;user     - read/write lockoutTime (unlock)
    These are the same ACEs the Delegation of Control wizard creates for the
    "Reset user passwords and force password change at next logon" task, plus unlock.
    -Revoke removes all ACEs for the trustee on that OU (dsacls /R).

.PARAMETER OUDistinguishedName
    Target OU.

.PARAMETER Trustee
    Group receiving the rights (DOMAIN\group).

.PARAMETER Revoke
    Remove the trustee's ACEs instead of granting.

.EXAMPLE
    .\Grant-HelpDeskPasswordReset.ps1 -WhatIf

.EXAMPLE
    .\Grant-HelpDeskPasswordReset.ps1 -OUDistinguishedName 'OU=Users,OU=Corp,DC=corp,DC=example,DC=com' -Trustee 'CORP\GG-HelpDesk'

.NOTES
    Lab: win-lab-02-02-ou-delegation-gmsa. Validation status: static review.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [ValidatePattern('^OU=.+,DC=.+$')]
    [string]$OUDistinguishedName = 'OU=Users,OU=Corp,DC=corp,DC=example,DC=com',

    [ValidatePattern('^[A-Za-z0-9-]+\\[A-Za-z0-9 _.-]+$')]
    [string]$Trustee = 'CORP\GG-HelpDesk',

    [switch]$Revoke
)

#Requires -Modules ActiveDirectory
$ErrorActionPreference = 'Stop'

if (-not (Get-ADOrganizationalUnit -Identity $OUDistinguishedName)) {
    throw "OU $OUDistinguishedName not found."
}

if ($Revoke) {
    if ($PSCmdlet.ShouldProcess($OUDistinguishedName, "Remove all ACEs for $Trustee")) {
        & dsacls.exe $OUDistinguishedName /R $Trustee | Out-Null
        if ($LASTEXITCODE -ne 0) { throw "dsacls /R failed with exit code $LASTEXITCODE" }
    }
}
else {
    $grants = @(
        "${Trustee}:CA;Reset Password;user",
        "${Trustee}:RPWP;pwdLastSet;user",
        "${Trustee}:RPWP;lockoutTime;user"
    )
    foreach ($g in $grants) {
        if ($PSCmdlet.ShouldProcess($OUDistinguishedName, "dsacls /I:S /G $g")) {
            & dsacls.exe $OUDistinguishedName /I:S /G $g | Out-Null
            if ($LASTEXITCODE -ne 0) { throw "dsacls failed for '$g' (exit $LASTEXITCODE)" }
        }
    }
}

# Report ACEs for the trustee via the AD: drive
Import-Module ActiveDirectory
$sid = (Get-ADGroup -Identity ($Trustee -split '\\')[1]).SID
(Get-Acl -Path "AD:$OUDistinguishedName").Access |
    Where-Object { $_.IdentityReference.Translate([System.Security.Principal.SecurityIdentifier]) -eq $sid } |
    Select-Object IdentityReference, ActiveDirectoryRights, ObjectType, InheritedObjectType, InheritanceType
