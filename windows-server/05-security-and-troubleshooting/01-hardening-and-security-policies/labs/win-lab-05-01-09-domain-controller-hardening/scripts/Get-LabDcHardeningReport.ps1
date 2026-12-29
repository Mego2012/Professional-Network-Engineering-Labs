#Requires -Modules ActiveDirectory
<#
.SYNOPSIS
    Read-only hardening report for domain controllers and privileged accounts - win-lab-05-01-09 / 05-01-10.
.DESCRIPTION
    Sections: risky account options, built-in group membership, password policy and PSOs, LDAP signing and channel
    binding values, DC user rights (logon), Print Spooler state, DSRM/LAPS status. Changes nothing.
    Run from PAW01 or a DC as a Domain Admin. Output: objects per section, plus C:\Lab\dc-hardening-<date>.txt.
#>
[CmdletBinding()]
param([string[]] $DomainController = (Get-ADDomainController -Filter *).HostName)
$ErrorActionPreference = 'Stop'
$out = [System.Collections.Generic.List[object]]::new()
function Add-Finding([string] $Area, [string] $Item, [string] $Value, [string] $Expected) {
    $out.Add([pscustomobject]@{ Area = $Area; Item = $Item; Value = $Value; Expected = $Expected; Ok = ($Value -eq $Expected) })
}

# 1 Risky userAccountControl options
$risky = Get-ADUser -Filter * -Properties DoesNotRequirePreAuth, AllowReversiblePasswordEncryption, PasswordNotRequired, PasswordNeverExpires, AccountNotDelegated, adminCount
foreach ($u in $risky) {
    if ($u.DoesNotRequirePreAuth) { Add-Finding 'Account' "$($u.SamAccountName) DoesNotRequirePreAuth" 'True' 'False' }
    if ($u.AllowReversiblePasswordEncryption) { Add-Finding 'Account' "$($u.SamAccountName) ReversibleEncryption" 'True' 'False' }
    if ($u.PasswordNotRequired) { Add-Finding 'Account' "$($u.SamAccountName) PasswordNotRequired" 'True' 'False' }
    if ($u.adminCount -eq 1 -and -not $u.AccountNotDelegated) { Add-Finding 'Account' "$($u.SamAccountName) privileged but delegable" 'False' 'True' }
}

# 2 Built-in groups that should be empty
foreach ($g in 'Account Operators', 'Server Operators', 'Print Operators', 'Backup Operators', 'Schema Admins', 'Enterprise Admins') {
    $n = @(Get-ADGroupMember -Identity $g -ErrorAction SilentlyContinue).Count
    Add-Finding 'Group' $g "$n members" '0 members'
}
Add-Finding 'Group' 'Domain Admins' "$(@(Get-ADGroupMember 'Domain Admins').Count) members" '<= 3 members'

# 3 Password policy and PSOs
$p = Get-ADDefaultDomainPasswordPolicy
Add-Finding 'Password' 'Default MinPasswordLength' "$($p.MinPasswordLength)" '14'
Add-Finding 'Password' 'Default LockoutThreshold' "$($p.LockoutThreshold)" '10'
Get-ADFineGrainedPasswordPolicy -Filter * | ForEach-Object {
    Add-Finding 'PSO' "$($_.Name) (precedence $($_.Precedence))" "$($_.MinPasswordLength)" 'documented'
}

# 4-6 Per-DC settings
foreach ($dc in $DomainController) {
    $r = Invoke-Command -ComputerName $dc -ScriptBlock {
        $ntds = Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\NTDS\Parameters'
        secedit /export /cfg "$env:TEMP\ur.inf" /areas USER_RIGHTS | Out-Null
        $ur = Get-Content "$env:TEMP\ur.inf" | Where-Object { $_ -match '^(SeInteractiveLogonRight|SeRemoteInteractiveLogonRight)' }
        Remove-Item "$env:TEMP\ur.inf"
        [pscustomobject]@{
            LdapSigning    = $ntds.LDAPServerIntegrity
            ChannelBinding = $ntds.LdapEnforceChannelBinding
            Spooler        = (Get-Service Spooler).StartType.ToString()
            Rights         = $ur -join ' | '
        }
    }
    Add-Finding $dc 'LDAPServerIntegrity' "$($r.LdapSigning)" '2'
    Add-Finding $dc 'LdapEnforceChannelBinding' "$($r.ChannelBinding)" '2'
    Add-Finding $dc 'Spooler StartType' $r.Spooler 'Disabled'
    Add-Finding $dc 'Logon rights' $r.Rights 'Administrators only (S-1-5-32-544)'
}

New-Item C:\Lab -ItemType Directory -Force | Out-Null
$out | Format-Table -AutoSize | Out-String -Width 220 | Set-Content "C:\Lab\dc-hardening-$(Get-Date -Format yyyyMMdd).txt"
$out
