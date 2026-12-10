<#
.SYNOPSIS
    Attaches BR2-RODC01 to its staged RODC account (second stage of a staged RODC installation).

.DESCRIPTION
    Implements Task 4 of lab win-lab-02-01-02-branch-rodc-prp. Run on BR2-RODC01, signed in as a member of
    CORP\GG-BR2-RODC-Admins or with that credential: the delegated group can complete the promotion of the staged
    account without being Domain Admins. Steps:
      1. Static IP 10.2.100.10/24, gateway 10.2.100.1, DNS 10.0.100.10 (a writable DC across the WAN)
      2. Install-WindowsFeature AD-Domain-Services -IncludeManagementTools
      3. Install-ADDSDomainController -UseExistingAccount (DSRM password via Read-Host -AsSecureString)
    After the reboot set the DNS client to 127.0.0.1 first, HQ DC second (Task 5).

.PARAMETER DomainName
    DNS name of the domain. Default corp.example.com.

.PARAMETER Credential
    Member of GG-BR2-RODC-Admins (or Domain Admins).

.PARAMETER InterfaceAlias
    Adapter to configure. Default Ethernet.

.EXAMPLE
    .\Install-LabRodc.ps1 -Credential (Get-Credential CORP\br2admin) -WhatIf

.NOTES
    Lab: win-lab-02-01-02-branch-rodc-prp. Validation status: static review - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateNotNullOrEmpty()]
    [string]$DomainName = 'corp.example.com',

    [Parameter(Mandatory)]
    [System.Management.Automation.PSCredential]
    [System.Management.Automation.Credential()]
    $Credential,

    [ValidateNotNullOrEmpty()]
    [string]$InterfaceAlias = 'Ethernet'
)

$ErrorActionPreference = 'Stop'

if ($PSCmdlet.ShouldProcess($InterfaceAlias, 'Set 10.2.100.10/24 gw 10.2.100.1 DNS 10.0.100.10')) {
    Set-NetIPInterface -InterfaceAlias $InterfaceAlias -Dhcp Disabled
    Get-NetIPAddress -InterfaceAlias $InterfaceAlias -AddressFamily IPv4 -ErrorAction SilentlyContinue | Remove-NetIPAddress -Confirm:$false
    Get-NetRoute -InterfaceAlias $InterfaceAlias -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Remove-NetRoute -Confirm:$false
    $null = New-NetIPAddress -InterfaceAlias $InterfaceAlias -IPAddress 10.2.100.10 -PrefixLength 24 -DefaultGateway 10.2.100.1
    Set-DnsClientServerAddress -InterfaceAlias $InterfaceAlias -ServerAddresses 10.0.100.10, 10.0.100.11
}

if (-not (Resolve-DnsName -Name "_ldap._tcp.dc._msdcs.$DomainName" -Type SRV -ErrorAction SilentlyContinue)) {
    throw "Cannot resolve the DC locator SRV record for $DomainName - check routing through RTR01 and the DNS client."
}

if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Install-WindowsFeature AD-Domain-Services')) {
    $null = Install-WindowsFeature -Name AD-Domain-Services -IncludeManagementTools
}

if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, "Install-ADDSDomainController -UseExistingAccount ($DomainName) and restart")) {
    $dsrm = Read-Host -Prompt 'DSRM (Directory Services Restore Mode) password for this RODC' -AsSecureString
    Install-ADDSDomainController -DomainName $DomainName -UseExistingAccount -Credential $Credential `
        -SafeModeAdministratorPassword $dsrm -Force
}
