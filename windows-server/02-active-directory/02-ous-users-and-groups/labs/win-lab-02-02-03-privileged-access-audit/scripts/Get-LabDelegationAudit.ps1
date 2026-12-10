<#
.SYNOPSIS
    Read-only audit of privileged access: OU delegations, privileged group membership, orphaned adminCount,
    password policy coverage and Protected Users.

.DESCRIPTION
    Used throughout lab win-lab-02-02-03-privileged-access-audit. Produces findings with a Severity:
      Delegation     : explicit (non-inherited) Allow ACEs on OUs under -SearchBase granted to non-built-in
                       principals; GenericAll / WriteDacl / WriteOwner are High, others Info
      PrivilegedGroup: members (recursive) of Domain/Enterprise/Schema Admins, Administrators and the
                       operator groups (Account, Server, Backup, Print Operators should normally be empty)
      OrphanAdminCount: users with adminCount=1 that are no longer in any protected group (inheritance stays off)
      PasswordPolicy : resultant PSO per privileged user (Get-ADUserResultantPasswordPolicy), PSOs applied to
                       non-security groups
      ProtectedUsers : privileged users that are NOT in Protected Users
    Output can be piped to Export-Csv for the audit file.

.PARAMETER SearchBase
    Root for the OU delegation scan. Default OU=Corp,DC=corp,DC=example,DC=com

.EXAMPLE
    .\Get-LabDelegationAudit.ps1 | Sort-Object Severity, Area | Format-Table -AutoSize -Wrap

.NOTES
    Lab: win-lab-02-02-03-privileged-access-audit. Validation status: static review - not executed.
#>
[CmdletBinding()]
param(
    [ValidatePattern('^OU=.+,DC=.+$')]
    [string]$SearchBase = 'OU=Corp,DC=corp,DC=example,DC=com'
)

$ErrorActionPreference = 'Stop'
Import-Module ActiveDirectory
$out = [System.Collections.Generic.List[object]]::new()
function Add-Finding ([string]$Area, [string]$Severity, [string]$Object, [string]$Detail) {
    $out.Add([pscustomobject]@{ Area = $Area; Severity = $Severity; Object = $Object; Detail = $Detail })
}

# 1. OU delegations
$skip = '^(NT AUTHORITY|BUILTIN|CORP\\(Domain Admins|Enterprise Admins|Enterprise Read-only Domain Controllers|Key Admins|Enterprise Key Admins)|Everyone|CREATOR OWNER)'
foreach ($ou in Get-ADOrganizationalUnit -SearchBase $SearchBase -Filter *) {
    $acl = Get-Acl -Path ("AD:\" + $ou.DistinguishedName)
    foreach ($ace in $acl.Access | Where-Object { -not $_.IsInherited -and $_.AccessControlType -eq 'Allow' }) {
        $who = $ace.IdentityReference.Value
        if ($who -match $skip) { continue }
        $rights = $ace.ActiveDirectoryRights.ToString()
        $sev = if ($rights -match 'GenericAll|WriteDacl|WriteOwner') { 'High' } else { 'Info' }
        Add-Finding 'Delegation' $sev $ou.DistinguishedName "$who : $rights (object type $($ace.ObjectType), inherit $($ace.InheritanceType))"
    }
}

# 2. Privileged groups
$priv = 'Domain Admins', 'Enterprise Admins', 'Schema Admins', 'Administrators'
$ops = 'Account Operators', 'Server Operators', 'Backup Operators', 'Print Operators'
$privUsers = @{}
foreach ($g in $priv + $ops) {
    foreach ($m in Get-ADGroupMember -Identity $g -Recursive -ErrorAction SilentlyContinue | Where-Object objectClass -EQ 'user') {
        $sev = if ($g -in $ops) { 'High' } else { 'Info' }
        Add-Finding 'PrivilegedGroup' $sev $m.SamAccountName "member of $g"
        $privUsers[$m.SamAccountName] = $true
    }
}

# 3. Orphaned adminCount
foreach ($u in Get-ADUser -LDAPFilter '(adminCount=1)' -Properties adminCount, nTSecurityDescriptor) {
    if ($privUsers.ContainsKey($u.SamAccountName) -or $u.SamAccountName -eq 'krbtgt') { continue }
    $protected = $u.nTSecurityDescriptor.AreAccessRulesProtected
    Add-Finding 'OrphanAdminCount' 'High' $u.SamAccountName "adminCount=1 but not in a protected group; inheritance disabled=$protected"
}

# 4. Password policies
foreach ($pso in Get-ADFineGrainedPasswordPolicy -Filter *) {
    foreach ($s in Get-ADFineGrainedPasswordPolicySubject -Identity $pso) {
        $obj = Get-ADObject -Identity $s.DistinguishedName -Properties groupType
        if ($obj.ObjectClass -eq 'group' -and -not ($obj.groupType -band 0x80000000)) {
            Add-Finding 'PasswordPolicy' 'High' $pso.Name "applied to DISTRIBUTION group $($obj.Name) - has no effect"
        }
    }
    if ($pso.MinPasswordLength -lt 12 -or -not $pso.ComplexityEnabled) {
        Add-Finding 'PasswordPolicy' 'Medium' $pso.Name "weak: length $($pso.MinPasswordLength), complexity $($pso.ComplexityEnabled), precedence $($pso.Precedence)"
    }
}
foreach ($sam in $privUsers.Keys) {
    $r = Get-ADUserResultantPasswordPolicy -Identity $sam
    $name = if ($r) { "$($r.Name) (precedence $($r.Precedence))" } else { 'Default Domain Policy' }
    Add-Finding 'PasswordPolicy' 'Info' $sam "resultant: $name"
}

# 5. Protected Users
$pu = @(Get-ADGroupMember -Identity 'Protected Users' | Select-Object -ExpandProperty SamAccountName)
foreach ($sam in $privUsers.Keys | Where-Object { $_ -notin $pu -and $_ -ne 'Administrator' }) {
    Add-Finding 'ProtectedUsers' 'Medium' $sam 'privileged but not in Protected Users'
}

$out
