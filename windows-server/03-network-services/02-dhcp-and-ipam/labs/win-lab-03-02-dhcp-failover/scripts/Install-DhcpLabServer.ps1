#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Installs and authorizes a DHCP server for lab win-lab-03-02-dhcp-failover.

.DESCRIPTION
    Run on SRV-DHCP01 and SRV-DHCP02. The script
      1. installs the DHCP role and management tools,
      2. creates the local DHCP Administrators / DHCP Users groups,
      3. authorizes the server in Active Directory (Enterprise Admin rights required),
      4. sets server-level options 006 and 015 (not replicated by failover, so run on both partners),
      5. configures DNS dynamic updates on behalf of clients with a dedicated credential
         obtained through Get-Credential.

.PARAMETER DnsServer
    DNS server address(es) for option 006.

.PARAMETER DnsDomain
    DNS suffix for option 015.

.PARAMETER DnsUpdateCredential
    Credential used by the DHCP server to register records. Prompted for if omitted.

.PARAMETER IPAddress
    Address used for AD authorization. Defaults to the first IPv4 address on the host.

.EXAMPLE
    .\Install-DhcpLabServer.ps1 -DnsServer 10.0.100.10 -DnsDomain corp.example.com -WhatIf

.NOTES
    Lab: win-lab-03-02-dhcp-failover. Static review only.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateCount(1, 3)]
    [ipaddress[]]$DnsServer,

    [Parameter(Mandatory)]
    [ValidatePattern('^[a-z0-9.-]+$')]
    [string]$DnsDomain,

    [System.Management.Automation.PSCredential]
    [System.Management.Automation.Credential()]
    $DnsUpdateCredential = [System.Management.Automation.PSCredential]::Empty,

    [ipaddress]$IPAddress
)

$ErrorActionPreference = 'Stop'
$fqdn = ([System.Net.Dns]::GetHostEntry($env:COMPUTERNAME)).HostName.ToLower()
if (-not $IPAddress) {
    $IPAddress = (Get-NetIPAddress -AddressFamily IPv4 -PrefixOrigin Manual | Select-Object -First 1).IPAddress
}

if (-not (Get-WindowsFeature -Name DHCP).Installed) {
    if ($PSCmdlet.ShouldProcess($fqdn, 'Install DHCP Server role')) {
        Install-WindowsFeature -Name DHCP -IncludeManagementTools | Out-Null
    }
}
Import-Module DhcpServer

if ($PSCmdlet.ShouldProcess($fqdn, 'Create DHCP security groups')) {
    Add-DhcpServerSecurityGroup
    Restart-Service -Name DHCPServer
}

$authorized = Get-DhcpServerInDC | Where-Object { $_.DnsName -eq $fqdn }
if (-not $authorized -and $PSCmdlet.ShouldProcess($fqdn, "Authorize in AD with $IPAddress")) {
    Add-DhcpServerInDC -DnsName $fqdn -IPAddress $IPAddress
    # Mark post-install configuration complete so Server Manager stops prompting
    Set-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\ServerManager\Roles\12' -Name 'ConfigurationState' -Value 2
}

if ($PSCmdlet.ShouldProcess($fqdn, "Set server options 006=$($DnsServer -join ',') 015=$DnsDomain")) {
    Set-DhcpServerv4OptionValue -DnsServer ($DnsServer | ForEach-Object IPAddressToString) -DnsDomain $DnsDomain -Force
}

if ($PSCmdlet.ShouldProcess($fqdn, 'Configure secure DNS dynamic updates on behalf of clients')) {
    Set-DhcpServerv4DnsSetting -DynamicUpdates Always -DeleteDnsRROnLeaseExpiry $true -UpdateDnsRRForOlderClients $true
    if ($DnsUpdateCredential -eq [System.Management.Automation.PSCredential]::Empty) {
        $DnsUpdateCredential = Get-Credential -Message 'DNS update account (for example CORP\svc-dhcpdns)'
    }
    Set-DhcpServerDnsCredential -Credential $DnsUpdateCredential -ComputerName $fqdn
}

Get-DhcpServerInDC | Format-Table DnsName, IPAddress -AutoSize
