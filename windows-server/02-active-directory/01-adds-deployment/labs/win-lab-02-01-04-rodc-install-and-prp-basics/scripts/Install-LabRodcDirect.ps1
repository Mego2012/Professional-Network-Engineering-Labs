<#
.SYNOPSIS
    One-step (non-staged) RODC installation of RODC01 with an RODC-specific allow group.

.DESCRIPTION
    Implements Tasks 2-3 of lab win-lab-02-01-04-rodc-install-and-prp-basics. Run on RODC01 as a Domain Admin
    (a direct installation needs Domain Admin rights; Lab 02-01-02 shows the staged alternative). Steps:
      1. Static IP 10.0.100.12/24, gateway 10.0.100.1, DNS 10.0.100.10 (a writable DC)
      2. Checks that a writable DC is reachable through the locator
      3. Installs AD DS and runs Install-ADDSDomainController -ReadOnlyReplica with
         -AllowPasswordReplicationAccountName GG-RODC01-Allowed (the group must exist - Task 1)

.PARAMETER Credential
    Domain Admin credential, e.g. CORP\Administrator.

.PARAMETER InterfaceAlias
    Adapter to configure. Default Ethernet.

.EXAMPLE
    .\Install-LabRodcDirect.ps1 -Credential (Get-Credential CORP\Administrator) -WhatIf

.NOTES
    Lab: win-lab-02-01-04-rodc-install-and-prp-basics. Validation status: static review - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [System.Management.Automation.PSCredential]
    [System.Management.Automation.Credential()]
    $Credential,

    [ValidateNotNullOrEmpty()]
    [string]$InterfaceAlias = 'Ethernet'
)

$ErrorActionPreference = 'Stop'
$domain = 'corp.example.com'

if ($PSCmdlet.ShouldProcess($InterfaceAlias, 'Set 10.0.100.12/24 gw 10.0.100.1 DNS 10.0.100.10')) {
    Set-NetIPInterface -InterfaceAlias $InterfaceAlias -Dhcp Disabled
    Get-NetIPAddress -InterfaceAlias $InterfaceAlias -AddressFamily IPv4 -ErrorAction SilentlyContinue | Remove-NetIPAddress -Confirm:$false
    Get-NetRoute -InterfaceAlias $InterfaceAlias -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Remove-NetRoute -Confirm:$false
    $null = New-NetIPAddress -InterfaceAlias $InterfaceAlias -IPAddress 10.0.100.12 -PrefixLength 24 -DefaultGateway 10.0.100.1
    Set-DnsClientServerAddress -InterfaceAlias $InterfaceAlias -ServerAddresses 10.0.100.10
}

# An RODC replicates inbound from a WRITABLE DC: the locator must find one.
& nltest.exe /dsgetdc:$domain /writable | Out-String | Write-Verbose
if ($LASTEXITCODE -ne 0 -and -not $WhatIfPreference) { throw "No writable DC of $domain found - check DNS (10.0.100.10) and the network." }

if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Install-WindowsFeature AD-Domain-Services')) {
    $null = Install-WindowsFeature -Name AD-Domain-Services -IncludeManagementTools
}

if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, "Install-ADDSDomainController -ReadOnlyReplica ($domain) and restart")) {
    $dsrm = Read-Host -Prompt 'DSRM password for RODC01' -AsSecureString
    Install-ADDSDomainController -DomainName $domain -ReadOnlyReplica -SiteName 'Default-First-Site-Name' -InstallDns `
        -AllowPasswordReplicationAccountName 'CORP\GG-RODC01-Allowed', 'CORP\Allowed RODC Password Replication Group' `
        -DenyPasswordReplicationAccountName 'BUILTIN\Administrators', 'BUILTIN\Server Operators', 'BUILTIN\Backup Operators', `
            'BUILTIN\Account Operators', 'CORP\Denied RODC Password Replication Group' `
        -Credential $Credential -SafeModeAdministratorPassword $dsrm -Force
}
