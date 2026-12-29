<#
.SYNOPSIS
    Builds the AGUDLP chain for \\SRV01\Sales across corp.example.com and emea.corp.example.com.

.DESCRIPTION
    Tasks 3-5 of lab win-lab-02-05-04-child-domain-trust-and-cross-domain-groups. Run on SRV01 (root-domain member with
    RSAT AD PowerShell) as an Enterprise Admin, or split the steps between DC01 and EMEA-DC01.
      A  Accounts  : hq-sales1 (CORP), emea-sales1 (EMEA) - passwords prompted
      G  Global    : GG-HQ-Sales (CORP), GG-EMEA-Sales (EMEA) - members only from their own domain
      U  Universal : UG-Sales-All (CORP) - contains both global groups (stored in the GC)
      DL Domain local: DL-SRV01-Sales-Modify (CORP) - contains UG-Sales-All; gets the share/NTFS permission
      P  Permission: share Sales on SRV01 (C:\Shares\Sales), Modify for DL-SRV01-Sales-Modify

.EXAMPLE
    .\New-LabCrossDomainGroups.ps1 -WhatIf

.NOTES
    Lab: win-lab-02-05-04-child-domain-trust-and-cross-domain-groups. Validation status: static review - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateNotNullOrEmpty()]
    [string]$RootServer = 'DC01.corp.example.com',

    [ValidateNotNullOrEmpty()]
    [string]$ChildServer = 'EMEA-DC01.emea.corp.example.com'
)

$ErrorActionPreference = 'Stop'
Import-Module ActiveDirectory
$rootOu = 'CN=Users,DC=corp,DC=example,DC=com'
$childOu = 'CN=Users,DC=emea,DC=corp,DC=example,DC=com'

if ($PSCmdlet.ShouldProcess('hq-sales1, emea-sales1', 'Create users')) {
    $pw = Read-Host -Prompt 'Initial password for the two test users' -AsSecureString
    New-ADUser -Server $RootServer -Name 'hq-sales1' -Path $rootOu -AccountPassword $pw -Enabled $true
    New-ADUser -Server $ChildServer -Name 'emea-sales1' -Path $childOu -AccountPassword $pw -Enabled $true `
        -UserPrincipalName 'emea-sales1@emea.corp.example.com'
}

if ($PSCmdlet.ShouldProcess('GG-HQ-Sales, GG-EMEA-Sales, UG-Sales-All, DL-SRV01-Sales-Modify', 'Create and nest groups')) {
    New-ADGroup -Server $RootServer -Name 'GG-HQ-Sales' -GroupScope Global -Path $rootOu
    New-ADGroup -Server $ChildServer -Name 'GG-EMEA-Sales' -GroupScope Global -Path $childOu
    New-ADGroup -Server $RootServer -Name 'UG-Sales-All' -GroupScope Universal -Path $rootOu
    New-ADGroup -Server $RootServer -Name 'DL-SRV01-Sales-Modify' -GroupScope DomainLocal -Path $rootOu

    Add-ADGroupMember -Server $RootServer -Identity 'GG-HQ-Sales' -Members 'hq-sales1'
    Add-ADGroupMember -Server $ChildServer -Identity 'GG-EMEA-Sales' -Members 'emea-sales1'
    # Cross-domain member: pass the object retrieved from the child domain's DC.
    $emeaGroup = Get-ADGroup -Server $ChildServer -Identity 'GG-EMEA-Sales'
    Add-ADGroupMember -Server $RootServer -Identity 'UG-Sales-All' -Members (Get-ADGroup -Server $RootServer 'GG-HQ-Sales'), $emeaGroup
    Add-ADGroupMember -Server $RootServer -Identity 'DL-SRV01-Sales-Modify' -Members 'UG-Sales-All'
}

if ($PSCmdlet.ShouldProcess("$env:COMPUTERNAME C:\Shares\Sales", 'Create share and NTFS Modify for DL-SRV01-Sales-Modify')) {
    $null = New-Item -ItemType Directory -Path 'C:\Shares\Sales' -Force
    $null = New-SmbShare -Name 'Sales' -Path 'C:\Shares\Sales' -FullAccess 'CORP\Domain Admins' -ChangeAccess 'CORP\DL-SRV01-Sales-Modify'
    $acl = Get-Acl 'C:\Shares\Sales'
    $rule = [System.Security.AccessControl.FileSystemAccessRule]::new('CORP\DL-SRV01-Sales-Modify', 'Modify', 'ContainerInherit,ObjectInherit', 'None', 'Allow')
    $acl.AddAccessRule($rule)
    Set-Acl -Path 'C:\Shares\Sales' -AclObject $acl
}

# The member attribute lists DNs from both domains (Get-ADGroupMember can fail on cross-domain members).
(Get-ADGroup -Server $RootServer -Identity 'UG-Sales-All' -Properties member).member
