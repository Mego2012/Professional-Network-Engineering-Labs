<#
.SYNOPSIS
    Security+ lab 03-03: least-privilege administrative accounts - separate daily and admin identities and
    delegated rights instead of Domain Admins membership.
.NOTES
    The initial password is typed at a secure prompt (Read-Host -AsSecureString); never hard-code it.
#>
[CmdletBinding()]
param([string]$User = 'amira', [string]$OU = 'OU=Admins,OU=Corp,DC=corp,DC=example,DC=com')
Import-Module ActiveDirectory

$pw = Read-Host -AsSecureString "Initial password for adm-$User"
New-ADUser -Name "adm-$User" -SamAccountName "adm-$User" -UserPrincipalName "adm-$User@corp.example.com" `
    -Path $OU -AccountPassword $pw -Enabled $true -ChangePasswordAtLogon $true `
    -Description "Tier 1 server admin account of $User - no e-mail, no web browsing"

# Delegation: helpdesk-style rights on the Workstations OU only (reset passwords, unlock) - not Domain Admins
New-ADGroup -Name 'DL-Workstations-PwdReset' -GroupScope DomainLocal -Path 'OU=Groups,OU=Corp,DC=corp,DC=example,DC=com'
Add-ADGroupMember 'DL-Workstations-PwdReset' -Members "adm-$User"
$ou = 'OU=Workstations,OU=Corp,DC=corp,DC=example,DC=com'
dsacls $ou /I:S /G "CORP\DL-Workstations-PwdReset:CA;Reset Password;user" | Out-Null
dsacls $ou /I:S /G "CORP\DL-Workstations-PwdReset:WP;lockoutTime;user" | Out-Null

# Sensitive accounts cannot be delegated and get Kerberos-only, AES protections
Add-ADGroupMember 'Protected Users' -Members "adm-$User"
Set-ADUser "adm-$User" -AccountNotDelegated $true
Get-ADUser "adm-$User" -Properties MemberOf, AccountNotDelegated | Select-Object Name, AccountNotDelegated, MemberOf
