<#
.SYNOPSIS
    AD side of the perimeter design: site Azure-DMZ, PRP groups, service account, staged RODC account and an
    offline domain join blob for AZ-WEB1.

.DESCRIPTION
    Run on DC01 as Domain Admin (Tasks 2-3 of lab win-lab-06-01-03-azure-rodc-and-site-fault-hunt).
      1. Site Azure-DMZ, subnet 10.50.3.0/24 (more specific than 10.50.0.0/16 -> wins by longest match),
         site link Azure-DMZ-Link (Azure-WEU <-> Azure-DMZ, cost 50, 15 min).
      2. OU=Perimeter, groups GG-AZ-DMZ-Allowed (PRP allow) and GG-AZ-RODC-Admins (delegated RODC admins).
      3. Service account svc-web (password prompted), added to GG-AZ-DMZ-Allowed.
      4. Staged RODC account AZ-RODC1 in Azure-DMZ with the allow group and the delegated admin group.
      5. Computer account AZ-WEB1 provisioned with djoin.exe (offline domain join) and added to the allow group.
    The djoin blob contains the new computer's password: copy it to AZ-WEB1, use it, then delete it.

.PARAMETER BlobPath
    Where to write the offline domain join blob. Default C:\Lab\AZ-WEB1.djoin.

.EXAMPLE
    .\New-LabAzureRodcStaging.ps1 -WhatIf

.NOTES
    Lab: win-lab-06-01-03-azure-rodc-and-site-fault-hunt. Validation status: static review - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateNotNullOrEmpty()]
    [string]$BlobPath = 'C:\Lab\AZ-WEB1.djoin'
)

$ErrorActionPreference = 'Stop'
Import-Module ActiveDirectory
$domainDn = (Get-ADDomain).DistinguishedName
$ouDn = "OU=Perimeter,$domainDn"

if ($PSCmdlet.ShouldProcess('Azure-DMZ', 'Create site, subnet 10.50.3.0/24 and site link to Azure-WEU')) {
    New-ADReplicationSite -Name 'Azure-DMZ'
    New-ADReplicationSubnet -Name '10.50.3.0/24' -Site 'Azure-DMZ' -Location 'Azure West Europe perimeter'
    New-ADReplicationSiteLink -Name 'Azure-DMZ-Link' -SitesIncluded 'Azure-WEU', 'Azure-DMZ' -Cost 50 `
        -ReplicationFrequencyInMinutes 15 -InterSiteTransportProtocol IP
}

if ($PSCmdlet.ShouldProcess($ouDn, 'Create OU, groups and svc-web')) {
    New-ADOrganizationalUnit -Name 'Perimeter' -Path $domainDn
    New-ADGroup -Name 'GG-AZ-DMZ-Allowed' -GroupScope Global -Path $ouDn -Description 'PRP allow list of AZ-RODC1'
    New-ADGroup -Name 'GG-AZ-RODC-Admins' -GroupScope Global -Path $ouDn -Description 'Delegated local admins of AZ-RODC1'
    $pw = Read-Host -Prompt 'Password for CORP\svc-web (also needed for the IIS app pool)' -AsSecureString
    New-ADUser -Name 'svc-web' -SamAccountName 'svc-web' -UserPrincipalName 'svc-web@corp.example.com' -Path $ouDn `
        -AccountPassword $pw -Enabled $true -PasswordNeverExpires $true -CannotChangePassword $true `
        -Description 'App pool identity of AZ-WEB1 (perimeter)'
    Add-ADGroupMember -Identity 'GG-AZ-DMZ-Allowed' -Members 'svc-web'
}

if ($PSCmdlet.ShouldProcess('AZ-RODC1', 'Stage RODC account in Azure-DMZ')) {
    Add-ADDSReadOnlyDomainControllerAccount -DomainControllerAccountName 'AZ-RODC1' -DomainName 'corp.example.com' `
        -SiteName 'Azure-DMZ' -InstallDns -AllowPasswordReplicationAccountName 'GG-AZ-DMZ-Allowed' `
        -DelegatedAdministratorAccountName 'CORP\GG-AZ-RODC-Admins' -Force
}

if ($PSCmdlet.ShouldProcess('AZ-WEB1', "Provision offline domain join blob $BlobPath")) {
    $null = New-Item -ItemType Directory -Path (Split-Path $BlobPath) -Force
    & djoin.exe /provision /domain corp.example.com /machine AZ-WEB1 /machineou $ouDn /savefile $BlobPath
    if ($LASTEXITCODE -ne 0) { throw "djoin /provision failed with exit code $LASTEXITCODE" }
    Add-ADGroupMember -Identity 'GG-AZ-DMZ-Allowed' -Members (Get-ADComputer 'AZ-WEB1')
}

Get-ADComputer 'AZ-RODC1' -Properties 'msDS-RevealOnDemandGroup', 'msDS-NeverRevealGroup', managedBy -ErrorAction SilentlyContinue |
    Select-Object Name, managedBy, 'msDS-RevealOnDemandGroup', 'msDS-NeverRevealGroup'
