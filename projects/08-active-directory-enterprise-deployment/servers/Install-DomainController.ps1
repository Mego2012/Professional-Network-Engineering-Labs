<#
.SYNOPSIS
    Builds any of the four domain controllers of project 08-active-directory-enterprise-deployment:
    DC01 (forest root), DC02/DC03 (additional writable DCs) or RODC01 (read-only DC in BR2).

.DESCRIPTION
    One script, three roles, two phases:

      -Phase Network  Static IPv4, DNS client list, rename. Reboot afterwards.
      -Phase Promote  Installs AD DS + DNS and promotes according to -Role:
         ForestRoot  Install-ADDSForest for corp.example.com (NetBIOS CORP).
         Additional  Install-ADDSDomainController into -SiteName, GC + DNS.
         ReadOnly    Install-ADDSDomainController -ReadOnlyReplica into -SiteName with
                     a delegated RODC administrator group and the password replication
                     policy groups created by New-TieredAdminModel.ps1.

    Credentials come from Get-Credential; the DSRM password from Read-Host -AsSecureString.

    Reference values (README section 5):
      DC01   10.0.100.11  HQ   ForestRoot   DNS 127.0.0.1 then 10.0.100.12
      DC02   10.0.100.12  HQ   Additional   DNS 10.0.100.11
      DC03   10.1.100.11  BR1  Additional   DNS 10.0.100.11 (local DC added after promotion)
      RODC01 10.2.100.11  BR2  ReadOnly     DNS 10.0.100.11 (local DC added after promotion)

    Static review only - not executed on an emulator.

.EXAMPLE
    .\Install-DomainController.ps1 -Phase Network -NewComputerName DC03 -IPAddress 10.1.100.11 -DefaultGateway 10.1.100.1 -DnsServers 10.0.100.11

.EXAMPLE
    .\Install-DomainController.ps1 -Phase Promote -Role ReadOnly -SiteName BR2 -WhatIf
#>
#Requires -Version 5.1
#Requires -RunAsAdministrator
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('Network', 'Promote')]
    [string]$Phase,

    [ValidateSet('ForestRoot', 'Additional', 'ReadOnly')]
    [string]$Role = 'Additional',

    [ValidateNotNullOrEmpty()][string]$InterfaceAlias = 'Ethernet',
    [ValidatePattern('^[A-Za-z0-9-]{1,15}$')][string]$NewComputerName,
    [ValidatePattern('^\d{1,3}(\.\d{1,3}){3}$')][string]$IPAddress,
    [ValidateRange(8, 30)][int]$PrefixLength = 24,
    [ValidatePattern('^\d{1,3}(\.\d{1,3}){3}$')][string]$DefaultGateway,
    [string[]]$DnsServers = @('10.0.100.11'),

    [ValidateNotNullOrEmpty()][string]$DomainName = 'corp.example.com',
    [ValidateNotNullOrEmpty()][string]$NetbiosName = 'CORP',
    [ValidateSet('HQ', 'BR1', 'BR2')][string]$SiteName = 'HQ',
    [ValidateNotNullOrEmpty()][string]$RodcAdminGroup = 'GG-T1-RODC-Admins-BR2',
    [ValidateNotNullOrEmpty()][string]$RodcAllowedGroup = 'GG-RODC-Allowed-BR2'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if ($Phase -eq 'Network') {
    if (-not $IPAddress -or -not $DefaultGateway -or -not $NewComputerName) {
        throw 'Phase Network needs -NewComputerName, -IPAddress and -DefaultGateway.'
    }
    $nic = Get-NetAdapter -Name $InterfaceAlias
    if ($PSCmdlet.ShouldProcess($InterfaceAlias, "Static $IPAddress/$PrefixLength gw $DefaultGateway DNS $($DnsServers -join ',')")) {
        Set-NetIPInterface -InterfaceIndex $nic.ifIndex -Dhcp Disabled
        Get-NetIPAddress -InterfaceIndex $nic.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue |
            Remove-NetIPAddress -Confirm:$false
        New-NetIPAddress -InterfaceIndex $nic.ifIndex -IPAddress $IPAddress -PrefixLength $PrefixLength -DefaultGateway $DefaultGateway | Out-Null
        Set-DnsClientServerAddress -InterfaceIndex $nic.ifIndex -ServerAddresses $DnsServers
        # DCs must not register the address of any other adapter
        Set-DnsClient -InterfaceIndex $nic.ifIndex -RegisterThisConnectionsAddress $true
    }
    if ($env:COMPUTERNAME -ne $NewComputerName -and $PSCmdlet.ShouldProcess($env:COMPUTERNAME, "Rename to $NewComputerName")) {
        Rename-Computer -NewName $NewComputerName -Force
        Write-Warning 'Reboot before running -Phase Promote.'
    }
    return
}

if ($PSCmdlet.ShouldProcess('AD-Domain-Services, DNS', 'Install Windows features')) {
    Install-WindowsFeature -Name AD-Domain-Services, DNS -IncludeManagementTools | Out-Null
}
Import-Module ADDSDeployment
$dsrm = Read-Host -Prompt 'Directory Services Restore Mode password' -AsSecureString
$paths = @{ DatabasePath = 'C:\Windows\NTDS'; LogPath = 'C:\Windows\NTDS'; SysvolPath = 'C:\Windows\SYSVOL' }

switch ($Role) {
    'ForestRoot' {
        if ($PSCmdlet.ShouldProcess($DomainName, 'Create forest')) {
            Install-ADDSForest -DomainName $DomainName -DomainNetbiosName $NetbiosName -ForestMode 'WinThreshold' `
                -DomainMode 'WinThreshold' -InstallDns -SafeModeAdministratorPassword $dsrm @paths -Force
        }
    }
    'Additional' {
        $cred = Get-Credential -Message "CORP\Domain Admins account to promote into site $SiteName"
        if ($PSCmdlet.ShouldProcess("$env:COMPUTERNAME in $SiteName", 'Promote writable DC (GC + DNS)')) {
            Install-ADDSDomainController -DomainName $DomainName -Credential $cred -SiteName $SiteName -InstallDns `
                -NoGlobalCatalog:$false -SafeModeAdministratorPassword $dsrm @paths -Force
        }
    }
    'ReadOnly' {
        $cred = Get-Credential -Message 'CORP\Domain Admins account to create the RODC'
        if ($PSCmdlet.ShouldProcess("$env:COMPUTERNAME in $SiteName", 'Promote RODC (GC + read-only DNS)')) {
            Install-ADDSDomainController -DomainName $DomainName -Credential $cred -SiteName $SiteName -InstallDns `
                -ReadOnlyReplica -NoGlobalCatalog:$false `
                -DelegatedAdministratorAccountName "$NetbiosName\$RodcAdminGroup" `
                -AllowPasswordReplicationAccountName @("$NetbiosName\$RodcAllowedGroup") `
                -DenyPasswordReplicationAccountName @("$NetbiosName\Denied RODC Password Replication Group", 'BUILTIN\Administrators') `
                -SafeModeAdministratorPassword $dsrm @paths -Force
        }
    }
}
