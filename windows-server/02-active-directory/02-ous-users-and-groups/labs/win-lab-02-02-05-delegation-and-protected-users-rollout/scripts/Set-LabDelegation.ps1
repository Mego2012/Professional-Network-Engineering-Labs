#Requires -RunAsAdministrator
#Requires -Modules ActiveDirectory
<#
.SYNOPSIS
    win-lab-02-02-05 - least-privilege delegation with dsacls, a delegation report, and a Protected Users readiness check.
.DESCRIPTION
    -Part Delegate  : GG-Helpdesk  -> reset password + unlock (lockoutTime) on user objects below OU=Staff
                      GG-ServerOps -> create computer objects in OU=Servers and the validated writes needed to join
    -Part Report    : explicit (non-inherited) ACEs on the lab OUs for non-default principals
    -Part Readiness : Tier 0 candidates for Protected Users with blockers (SPN = service account, no AES keys because
                      the password predates -AesCutoff, computer accounts)
    Supports -WhatIf. Run on DC01 as a Domain Admin.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)] [ValidateSet('Delegate', 'Report', 'Readiness')] [string] $Part,
    [string] $DomainDn = 'DC=corp,DC=example,DC=com',
    [string] $Tier0Group = 'GG-Tier0-Admins',
    # date the domain functional level first reached 2008 or later - passwords set before it have no AES keys
    [datetime] $AesCutoff = (Get-Date).AddYears(-10)
)
$ErrorActionPreference = 'Stop'
$nb = (Get-ADDomain).NetBIOSName
$staff = "OU=Staff,$DomainDn"
$servers = "OU=Servers,$DomainDn"

switch ($Part) {
    'Delegate' {
        if ($PSCmdlet.ShouldProcess($staff, 'Helpdesk: reset password + unlock')) {
            dsacls.exe $staff /I:S /G "$nb\GG-Helpdesk:CA;Reset Password;user" "$nb\GG-Helpdesk:RPWP;lockoutTime;user" "$nb\GG-Helpdesk:RPWP;pwdLastSet;user" | Out-Null
        }
        if ($PSCmdlet.ShouldProcess($servers, 'ServerOps: create computers + join')) {
            dsacls.exe $servers /I:T /G "$nb\GG-ServerOps:CC;computer" | Out-Null
            dsacls.exe $servers /I:S /G "$nb\GG-ServerOps:CA;Reset Password;computer" "$nb\GG-ServerOps:WP;Account Restrictions;computer" `
                "$nb\GG-ServerOps:WS;Validated write to DNS host name;computer" "$nb\GG-ServerOps:WS;Validated write to service principal name;computer" | Out-Null
        }
    }
    'Report' {
        foreach ($ou in $staff, $servers) {
            (Get-Acl "AD:$ou").Access | Where-Object { -not $_.IsInherited -and $_.IdentityReference -like "$nb\*" } |
                Select-Object @{ n = 'OU'; e = { $ou } }, IdentityReference, ActiveDirectoryRights, AccessControlType,
                    @{ n = 'Object'; e = { $_.InheritedObjectType } }, @{ n = 'Property'; e = { $_.ObjectType } }, InheritanceType
        }
    }
    'Readiness' {
        Get-ADGroupMember $Tier0Group -Recursive | ForEach-Object {
            $o = Get-ADObject $_.distinguishedName -Properties servicePrincipalName, pwdLastSet, objectClass, 'msDS-SupportedEncryptionTypes'
            $set = [datetime]::FromFileTime($o.pwdLastSet)
            [pscustomobject]@{
                Name         = $_.SamAccountName
                Class        = $o.objectClass
                HasSpn       = [bool]$o.servicePrincipalName
                PwdLastSet   = $set
                AesLikely    = $set -gt $AesCutoff
                Candidate    = ($o.objectClass -eq 'user' -and -not $o.servicePrincipalName -and $set -gt $AesCutoff)
            }
        }
    }
}
