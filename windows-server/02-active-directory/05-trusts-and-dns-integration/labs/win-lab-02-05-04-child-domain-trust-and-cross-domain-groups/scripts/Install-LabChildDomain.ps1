<#
.SYNOPSIS
    Promotes EMEA-DC01 as the first DC of child domain emea.corp.example.com with a DNS delegation in the parent.

.DESCRIPTION
    Task 1 of lab win-lab-02-05-04-child-domain-trust-and-cross-domain-groups. Run on EMEA-DC01.
      1. Static IP 10.0.100.40/24, gateway 10.0.100.1, DNS 10.0.100.10 (parent DC) for the promotion
      2. Checks that the parent domain's DC locator records resolve
      3. Install-ADDSDomain -DomainType ChildDomain -NewDomainName emea -ParentDomainName corp.example.com
         -CreateDnsDelegation (the delegation is written into corp.example.com with the Enterprise Admin credential)
    The child domain gets an automatic two-way transitive parent-child trust; nothing else is needed for the trust.

.PARAMETER Credential
    Enterprise Admin of the forest (CORP\Administrator in the lab).

.EXAMPLE
    .\Install-LabChildDomain.ps1 -Credential (Get-Credential CORP\Administrator) -WhatIf

.NOTES
    Lab: win-lab-02-05-04-child-domain-trust-and-cross-domain-groups. Validation status: static review - not executed.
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

if ($PSCmdlet.ShouldProcess($InterfaceAlias, 'Set 10.0.100.40/24 gw 10.0.100.1 DNS 10.0.100.10')) {
    Set-NetIPInterface -InterfaceAlias $InterfaceAlias -Dhcp Disabled
    Get-NetIPAddress -InterfaceAlias $InterfaceAlias -AddressFamily IPv4 -ErrorAction SilentlyContinue | Remove-NetIPAddress -Confirm:$false
    Get-NetRoute -InterfaceAlias $InterfaceAlias -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Remove-NetRoute -Confirm:$false
    $null = New-NetIPAddress -InterfaceAlias $InterfaceAlias -IPAddress 10.0.100.40 -PrefixLength 24 -DefaultGateway 10.0.100.1
    Set-DnsClientServerAddress -InterfaceAlias $InterfaceAlias -ServerAddresses 10.0.100.10
}

if (-not (Resolve-DnsName -Name '_ldap._tcp.dc._msdcs.corp.example.com' -Type SRV -ErrorAction SilentlyContinue) -and -not $WhatIfPreference) {
    throw 'Cannot resolve the parent domain locator records - check DNS 10.0.100.10.'
}

if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Install-WindowsFeature AD-Domain-Services')) {
    $null = Install-WindowsFeature -Name AD-Domain-Services -IncludeManagementTools
}

if ($PSCmdlet.ShouldProcess('emea.corp.example.com', 'Install-ADDSDomain (child) with DNS delegation and restart')) {
    $dsrm = Read-Host -Prompt 'DSRM password for EMEA-DC01' -AsSecureString
    Install-ADDSDomain -DomainType ChildDomain -NewDomainName 'emea' -ParentDomainName 'corp.example.com' `
        -NewDomainNetbiosName 'EMEA' -InstallDns -CreateDnsDelegation -DnsDelegationCredential $Credential `
        -Credential $Credential -SafeModeAdministratorPassword $dsrm -Force
}
