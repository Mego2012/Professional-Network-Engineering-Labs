<#
.SYNOPSIS
    Creates the HelpDesk security group and a test user for the JEA lab.

.DESCRIPTION
    Implements Task 1 of lab win-lab-01-02-powershell-remoting-jea. Run on DC01 (or any
    host with the ActiveDirectory module) as a Domain Admin. Creates:
      * OU=Lab,DC=corp,DC=example,DC=com (if missing)
      * Global security group GG-SRV-Helpdesk
      * User helpdesk1 (member of GG-SRV-Helpdesk, NOT an administrator)
    The initial password is read interactively as a SecureString.

.PARAMETER SamAccountName
    Logon name of the test user (default helpdesk1).

.PARAMETER GroupName
    Name of the global group mapped to the JEA role (default GG-SRV-Helpdesk).

.PARAMETER OUPath
    Distinguished name of the OU that holds the lab objects.

.EXAMPLE
    .\New-HelpDeskTestAccount.ps1 -WhatIf

.NOTES
    Lab: win-lab-01-02-powershell-remoting-jea. Validation status: static review.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidatePattern('^[A-Za-z0-9._-]{1,20}$')]
    [string]$SamAccountName = 'helpdesk1',

    [ValidateNotNullOrEmpty()]
    [string]$GroupName = 'GG-SRV-Helpdesk',

    [ValidatePattern('^OU=.+,DC=.+$')]
    [string]$OUPath = 'OU=Lab,DC=corp,DC=example,DC=com'
)

#Requires -Modules ActiveDirectory
$ErrorActionPreference = 'Stop'

$ouName = ($OUPath -split ',')[0] -replace '^OU='
$ouParent = ($OUPath -split ',', 2)[1]
if (-not (Get-ADOrganizationalUnit -Filter "DistinguishedName -eq '$OUPath'")) {
    if ($PSCmdlet.ShouldProcess($OUPath, 'Create OU')) {
        New-ADOrganizationalUnit -Name $ouName -Path $ouParent -ProtectedFromAccidentalDeletion $true
    }
}

if (-not (Get-ADGroup -Filter "SamAccountName -eq '$GroupName'")) {
    if ($PSCmdlet.ShouldProcess($GroupName, 'Create global security group')) {
        New-ADGroup -Name $GroupName -SamAccountName $GroupName -GroupScope Global -GroupCategory Security `
            -Path $OUPath -Description 'JEA HelpDesk operators on member servers'
    }
}

if (-not (Get-ADUser -Filter "SamAccountName -eq '$SamAccountName'")) {
    if ($PSCmdlet.ShouldProcess($SamAccountName, 'Create user and add to group')) {
        $initial = Read-Host -Prompt "Initial password for $SamAccountName" -AsSecureString
        New-ADUser -Name $SamAccountName -SamAccountName $SamAccountName `
            -UserPrincipalName "$SamAccountName@corp.example.com" -Path $OUPath `
            -AccountPassword $initial -Enabled $true -ChangePasswordAtLogon $false
        Add-ADGroupMember -Identity $GroupName -Members $SamAccountName
    }
}

Get-ADGroupMember -Identity $GroupName -ErrorAction SilentlyContinue | Select-Object SamAccountName, objectClass
