<#
.SYNOPSIS
    Promotes a server to an additional domain controller (writable or RODC) in corp.example.com.

.DESCRIPTION
    Implements Task 3 of lab win-lab-02-01-first-domain-controller (and the optional RODC
    extension). Run on DC02 after Initialize-DomainControllerHost.ps1 with its DNS client
    pointing at DC01 (10.0.100.10). The script:
      1. Verifies that the DC locator SRV record for the domain resolves (catches the
         most common failure - wrong DNS client settings).
      2. Prompts for Domain Admin credentials (Get-Credential) and the DSRM password
         (Read-Host -AsSecureString).
      3. Runs Test-ADDSDomainControllerInstallation, then Install-ADDSDomainController
         with DNS and global catalog, replicating from the chosen source DC.
      4. With -ReadOnly, installs an RODC with a Password Replication Policy.

.PARAMETER DomainName
    Domain to join as a DC.

.PARAMETER ReplicationSourceDC
    FQDN of the DC to replicate from initially.

.PARAMETER SiteName
    AD site for the new DC (must exist; default Default-First-Site-Name).

.PARAMETER ReadOnly
    Install as a Read-Only Domain Controller.

.PARAMETER CachedAccountAllowList
    RODC only: accounts/groups whose passwords may be cached.

.PARAMETER DelegatedAdministrator
    RODC only: group granted local administration of the RODC.

.EXAMPLE
    .\Install-LabAdditionalDomainController.ps1 -WhatIf

.EXAMPLE
    .\Install-LabAdditionalDomainController.ps1 -ReadOnly -SiteName BR1 -CachedAccountAllowList 'CORP\GG-BR1-Staff'

.NOTES
    Lab: win-lab-02-01-first-domain-controller. Validation status: static review.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [ValidatePattern('^([a-z0-9-]+\.)+[a-z]{2,}$')]
    [string]$DomainName = 'corp.example.com',

    [ValidateNotNullOrEmpty()]
    [string]$ReplicationSourceDC = 'dc01.corp.example.com',

    [ValidateNotNullOrEmpty()]
    [string]$SiteName = 'Default-First-Site-Name',

    [switch]$ReadOnly,

    [ValidateNotNullOrEmpty()]
    [string[]]$CachedAccountAllowList,

    [ValidateNotNullOrEmpty()]
    [string]$DelegatedAdministrator
)

#Requires -RunAsAdministrator
$ErrorActionPreference = 'Stop'

$srv = "_ldap._tcp.dc._msdcs.$DomainName"
try {
    $records = Resolve-DnsName -Name $srv -Type SRV -DnsOnly -ErrorAction Stop | Where-Object Type -eq 'SRV'
    Write-Verbose ("DC locator records: {0}" -f ($records.NameTarget -join ', '))
}
catch {
    $dns = (Get-DnsClientServerAddress -AddressFamily IPv4 | Where-Object ServerAddresses).ServerAddresses -join ', '
    throw "Cannot resolve $srv using DNS server(s) $dns. Point the DNS client at an existing DC (10.0.100.10)."
}

Import-Module ADDSDeployment
$cred = Get-Credential -Message "Domain Admin for $DomainName" -UserName 'CORP\Administrator'
$dsrm = Read-Host -Prompt 'DSRM password for this DC' -AsSecureString

$params = @{
    DomainName                    = $DomainName
    Credential                    = $cred
    SiteName                      = $SiteName
    InstallDns                    = $true
    ReplicationSourceDC           = $ReplicationSourceDC
    DatabasePath                  = 'C:\Windows\NTDS'
    LogPath                       = 'C:\Windows\NTDS'
    SysvolPath                    = 'C:\Windows\SYSVOL'
    SafeModeAdministratorPassword = $dsrm
}
if ($ReadOnly) {
    $params.ReadOnlyReplica = $true
    if ($CachedAccountAllowList) { $params.AllowPasswordReplicationAccountName = $CachedAccountAllowList }
    if ($DelegatedAdministrator) { $params.DelegatedAdministratorAccountName = $DelegatedAdministrator }
}

$test = Test-ADDSDomainControllerInstallation @params -WarningAction SilentlyContinue
if ($test.Status -ne 'Success') {
    throw "Prerequisite check failed: $($test.Message)"
}

$kind = if ($ReadOnly) { 'RODC' } else { 'writable DC + GC + DNS' }
if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, "Install-ADDSDomainController ($kind) in $DomainName, site $SiteName")) {
    Install-ADDSDomainController @params -Force
}
