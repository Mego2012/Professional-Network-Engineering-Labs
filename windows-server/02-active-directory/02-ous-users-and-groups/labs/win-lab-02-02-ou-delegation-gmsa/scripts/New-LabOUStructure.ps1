<#
.SYNOPSIS
    Creates the Corp OU hierarchy and redirects default user/computer containers.

.DESCRIPTION
    Implements Task 1 of lab win-lab-02-02-ou-delegation-gmsa. Run on DC01 as a Domain
    Admin. Creates (idempotently, protected from accidental deletion):

      OU=Corp
        OU=Users      > OU=Finance, OU=Sales, OU=IT
        OU=Groups
        OU=Computers  > OU=Workstations
        OU=Servers    > OU=FileServers, OU=WebServers
        OU=ServiceAccounts
      OU=Admin

    Optionally redirects the default location for new users and computers with
    redirusr / redircmp so objects created without -Path no longer land in the
    CN=Users / CN=Computers containers.

.PARAMETER DomainDN
    Distinguished name of the domain.

.PARAMETER RedirectDefaults
    Run redirusr/redircmp after creating the OUs.

.EXAMPLE
    .\New-LabOUStructure.ps1 -WhatIf

.EXAMPLE
    .\New-LabOUStructure.ps1 -RedirectDefaults

.NOTES
    Lab: win-lab-02-02-ou-delegation-gmsa. Validation status: static review.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidatePattern('^DC=[^,]+(,DC=[^,]+)+$')]
    [string]$DomainDN = 'DC=corp,DC=example,DC=com',

    [switch]$RedirectDefaults
)

#Requires -Modules ActiveDirectory
$ErrorActionPreference = 'Stop'

# Parent-before-child order matters.
$ous = @(
    'OU=Corp', 'OU=Admin',
    'OU=Users,OU=Corp', 'OU=Finance,OU=Users,OU=Corp', 'OU=Sales,OU=Users,OU=Corp', 'OU=IT,OU=Users,OU=Corp',
    'OU=Groups,OU=Corp',
    'OU=Computers,OU=Corp', 'OU=Workstations,OU=Computers,OU=Corp',
    'OU=Servers,OU=Corp', 'OU=FileServers,OU=Servers,OU=Corp', 'OU=WebServers,OU=Servers,OU=Corp',
    'OU=ServiceAccounts,OU=Corp'
)

foreach ($relative in $ous) {
    $dn = "$relative,$DomainDN"
    $name = ($relative -split ',')[0] -replace '^OU='
    $parent = if ($relative -match ',') { "$(($relative -split ',', 2)[1]),$DomainDN" } else { $DomainDN }
    if (Get-ADOrganizationalUnit -Filter "DistinguishedName -eq '$dn'" -ErrorAction SilentlyContinue) {
        Write-Verbose "Exists: $dn"
        continue
    }
    if ($PSCmdlet.ShouldProcess($dn, 'Create OU')) {
        New-ADOrganizationalUnit -Name $name -Path $parent -ProtectedFromAccidentalDeletion $true
    }
}

if ($RedirectDefaults) {
    $userOU = "OU=Users,OU=Corp,$DomainDN"
    $compOU = "OU=Workstations,OU=Computers,OU=Corp,$DomainDN"
    if ($PSCmdlet.ShouldProcess($userOU, 'redirusr (default container for new users)')) { & redirusr.exe $userOU }
    if ($PSCmdlet.ShouldProcess($compOU, 'redircmp (default container for new computers)')) { & redircmp.exe $compOU }
}

Get-ADOrganizationalUnit -SearchBase "OU=Corp,$DomainDN" -Filter * -ErrorAction SilentlyContinue |
    Sort-Object { ($_.DistinguishedName -split ',').Count }, DistinguishedName |
    Select-Object DistinguishedName, ProtectedFromAccidentalDeletion
