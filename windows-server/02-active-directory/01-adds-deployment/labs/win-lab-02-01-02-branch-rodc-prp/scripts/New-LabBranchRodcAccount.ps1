<#
.SYNOPSIS
    Creates site BR2, its subnet and site link, the branch groups and a staged (pre-created) RODC account.

.DESCRIPTION
    Implements Tasks 2-3 of lab win-lab-02-01-02-branch-rodc-prp. Run on DC01 as a Domain Admin.
      1. Site BR2, subnet 10.2.100.0/24, site link HQ-BR2 (cost 200, replication every 60 min)
         (site HQ is the renamed Default-First-Site-Name; it is created if missing)
      2. OU=Branches\OU=BR2 with groups GG-BR2-Staff (allowed to cache) and GG-BR2-RODC-Admins (delegated admins)
      3. Add-ADDSReadOnlyDomainControllerAccount BR2-RODC01 in site BR2 with DNS and GC, the allowed group,
         and the delegated administrator group
    Built-in protections stay in place: 'Denied RODC Password Replication Group' is always on the deny list.

.PARAMETER RodcName
    Name of the RODC (default BR2-RODC01).

.PARAMETER DomainDN
    Domain distinguished name.

.EXAMPLE
    .\New-LabBranchRodcAccount.ps1 -WhatIf

.NOTES
    Lab: win-lab-02-01-02-branch-rodc-prp. Validation status: static review - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidatePattern('^[A-Za-z0-9-]{1,15}$')]
    [string]$RodcName = 'BR2-RODC01',

    [ValidatePattern('^DC=.+')]
    [string]$DomainDN = 'DC=corp,DC=example,DC=com'
)

$ErrorActionPreference = 'Stop'
Import-Module ActiveDirectory
$domain = (Get-ADDomain).DNSRoot

# 1. Sites
if (-not (Get-ADReplicationSite -Filter "Name -eq 'HQ'")) {
    if ($PSCmdlet.ShouldProcess('Default-First-Site-Name', 'Rename site to HQ')) {
        Get-ADObject -SearchBase (Get-ADRootDSE).ConfigurationNamingContext -Filter "objectClass -eq 'site' -and Name -eq 'Default-First-Site-Name'" |
            Rename-ADObject -NewName HQ
        if (-not (Get-ADReplicationSubnet -Filter "Name -eq '10.0.100.0/24'")) { New-ADReplicationSubnet -Name '10.0.100.0/24' -Site HQ }
    }
}
if (-not (Get-ADReplicationSite -Filter "Name -eq 'BR2'") -and $PSCmdlet.ShouldProcess('BR2', 'Create site, subnet 10.2.100.0/24 and site link HQ-BR2')) {
    New-ADReplicationSite -Name BR2 -Description 'Branch 2 - RODC only'
    New-ADReplicationSubnet -Name '10.2.100.0/24' -Site BR2 -Location 'Branch 2'
    New-ADReplicationSiteLink -Name HQ-BR2 -SitesIncluded HQ, BR2 -Cost 200 -ReplicationFrequencyInMinutes 60 -InterSiteTransportProtocol IP
}

# 2. OU and groups
$branchOu = "OU=BR2,OU=Branches,$DomainDN"
if (-not (Get-ADOrganizationalUnit -Filter "DistinguishedName -eq '$branchOu'") -and $PSCmdlet.ShouldProcess($branchOu, 'Create OUs')) {
    if (-not (Get-ADOrganizationalUnit -Filter "DistinguishedName -eq 'OU=Branches,$DomainDN'")) {
        New-ADOrganizationalUnit -Name Branches -Path $DomainDN
    }
    New-ADOrganizationalUnit -Name BR2 -Path "OU=Branches,$DomainDN"
}
foreach ($g in 'GG-BR2-Staff', 'GG-BR2-RODC-Admins', 'GG-BR2-Computers') {
    if (-not (Get-ADGroup -Filter "Name -eq '$g'") -and $PSCmdlet.ShouldProcess($g, 'Create global security group')) {
        New-ADGroup -Name $g -GroupScope Global -GroupCategory Security -Path $branchOu
    }
}

# 3. Staged RODC account
if (Get-ADComputer -Filter "Name -eq '$RodcName'") {
    Write-Warning "Computer account $RodcName already exists - skipping staging."
}
elseif ($PSCmdlet.ShouldProcess($RodcName, "Add-ADDSReadOnlyDomainControllerAccount in site BR2 (DNS, GC, PRP, delegated admins)")) {
    Add-ADDSReadOnlyDomainControllerAccount -DomainControllerAccountName $RodcName -DomainName $domain -SiteName BR2 `
        -InstallDns -DelegatedAdministratorAccountName 'CORP\GG-BR2-RODC-Admins' `
        -AllowPasswordReplicationAccountName 'CORP\GG-BR2-Staff', 'CORP\GG-BR2-Computers' -Force
}

Get-ADDomainControllerPasswordReplicationPolicy -Identity $RodcName -Allowed -ErrorAction SilentlyContinue | Select-Object @{ n = 'List'; e = { 'Allowed' } }, Name
Get-ADDomainControllerPasswordReplicationPolicy -Identity $RodcName -Denied -ErrorAction SilentlyContinue | Select-Object @{ n = 'List'; e = { 'Denied' } }, Name
