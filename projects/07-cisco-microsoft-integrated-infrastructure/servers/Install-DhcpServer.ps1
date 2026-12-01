<#
.SYNOPSIS
    Prepares SRV-NET01 and builds the DHCP service that answers the ip helper-address
    relays on HQ-CSW1 (project 07-cisco-microsoft-integrated-infrastructure).

.DESCRIPTION
    -Phase Prepare : static IP 10.0.100.13/24, DNS = DC01/DC02, rename and join
                     corp.example.com (credentials from Get-Credential). Reboots.
    -Phase Dhcp    : installs the DHCP role, creates the DHCP security groups,
                     authorises the server in AD, configures DNS dynamic-update
                     credentials (a dedicated low-privilege account, so records
                     are not owned by the DHCP computer account) and creates one
                     scope per relayed VLAN:

        VLAN 10 USERS     10.0.10.0/24  .50-.250  8 days
        VLAN 20 VOICE     10.0.20.0/24  .50-.250  8 days, option 150 (TFTP/CUCM)
        VLAN 30 GUEST     10.0.30.0/24  .50-.250  4 hours, no domain suffix
        VLAN 40 PRINTERS  10.0.40.0/24  .50-.100  8 days, reservation PRN01

    The relay agent (SVI) sets giaddr to the SVI address, and Windows DHCP picks
    the scope whose subnet contains giaddr - which is why every SVI address must
    lie inside its scope's subnet and why no extra configuration is needed here.

    Static review only - not executed on an emulator.

.EXAMPLE
    .\Install-DhcpServer.ps1 -Phase Prepare -WhatIf

.EXAMPLE
    .\Install-DhcpServer.ps1 -Phase Dhcp -Verbose
#>
#Requires -Version 5.1
#Requires -RunAsAdministrator
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('Prepare', 'Dhcp')]
    [string]$Phase,

    [ValidateNotNullOrEmpty()][string]$InterfaceAlias = 'Ethernet',
    [ValidatePattern('^[A-Za-z0-9-]{1,15}$')][string]$NewComputerName = 'SRV-NET01',
    [ValidatePattern('^\d{1,3}(\.\d{1,3}){3}$')][string]$IPAddress = '10.0.100.13',
    [ValidatePattern('^\d{1,3}(\.\d{1,3}){3}$')][string]$DefaultGateway = '10.0.100.1',
    [ValidateNotNullOrEmpty()][string[]]$DnsServers = @('10.0.100.11', '10.0.100.12'),
    [ValidateNotNullOrEmpty()][string]$DomainName = 'corp.example.com',
    [ValidatePattern('^\d{1,3}(\.\d{1,3}){3}$')][string]$NtpServer = '10.0.0.2',
    [ValidatePattern('^\d{1,3}(\.\d{1,3}){3}$')][string]$VoiceTftpServer = '10.0.100.30',
    [ValidatePattern('^([0-9A-Fa-f]{2}-){5}[0-9A-Fa-f]{2}$')][string]$Prn01Mac = '00-50-56-00-40-01'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if ($Phase -eq 'Prepare') {
    $nic = Get-NetAdapter -Name $InterfaceAlias
    if ($PSCmdlet.ShouldProcess($InterfaceAlias, "Static $IPAddress/24, DNS $($DnsServers -join ',')")) {
        Set-NetIPInterface -InterfaceIndex $nic.ifIndex -Dhcp Disabled
        Get-NetIPAddress -InterfaceIndex $nic.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue |
            Remove-NetIPAddress -Confirm:$false
        New-NetIPAddress -InterfaceIndex $nic.ifIndex -IPAddress $IPAddress -PrefixLength 24 -DefaultGateway $DefaultGateway | Out-Null
        Set-DnsClientServerAddress -InterfaceIndex $nic.ifIndex -ServerAddresses $DnsServers
    }
    $joinCred = Get-Credential -Message "Account allowed to join computers to $DomainName"
    if ($PSCmdlet.ShouldProcess($DomainName, "Join as $NewComputerName")) {
        Add-Computer -DomainName $DomainName -NewName $NewComputerName -Credential $joinCred `
            -OUPath ("OU=Servers,OU=CORP," + (($DomainName -split '\.' | ForEach-Object { "DC=$_" }) -join ',')) -Restart
    }
    return
}

# ------------------------------- DHCP -------------------------------------
if (-not (Get-WindowsFeature -Name DHCP).Installed -and $PSCmdlet.ShouldProcess('DHCP', 'Install role')) {
    Install-WindowsFeature -Name DHCP -IncludeManagementTools | Out-Null
}
Import-Module DhcpServer

$fqdn = "$env:COMPUTERNAME.$DomainName".ToLower()
if ($PSCmdlet.ShouldProcess($fqdn, 'Create DHCP security groups and authorise in AD')) {
    Add-DhcpServerSecurityGroup
    Restart-Service -Name DHCPServer
    if (-not (Get-DhcpServerInDC | Where-Object { $_.IPAddress -eq $IPAddress })) {
        Add-DhcpServerInDC -DnsName $fqdn -IPAddress $IPAddress
    }
    # Clear the Server Manager post-install notification
    Set-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\ServerManager\Roles\12' -Name 'ConfigurationState' -Value 2
}

$dnsCred = Get-Credential -Message 'Dedicated DHCP DNS update account (e.g. CORP\svc-dhcp-dns, Domain Users only)'
if ($PSCmdlet.ShouldProcess('DHCP', 'Set DNS dynamic-update credential and policy')) {
    Set-DhcpServerDnsCredential -Credential $dnsCred
    Set-DhcpServerv4DnsSetting -DynamicUpdates OnClientRequest -DeleteDnsRROnLeaseExpiry $true -UpdateDnsRRForOlderClients $true
}

# Server-wide options
if ($PSCmdlet.ShouldProcess('DHCP server options', "DNS $($DnsServers -join ','), domain $DomainName, NTP $NtpServer")) {
    Set-DhcpServerv4OptionValue -DnsServer $DnsServers -DnsDomain $DomainName
    Set-DhcpServerv4OptionValue -OptionId 42 -Value $NtpServer
}

# Option 150 (Cisco TFTP server list) is not predefined
if (-not (Get-DhcpServerv4OptionDefinition -OptionId 150 -ErrorAction SilentlyContinue) -and
    $PSCmdlet.ShouldProcess('Option 150', 'Define Cisco TFTP option')) {
    Add-DhcpServerv4OptionDefinition -OptionId 150 -Name 'Cisco TFTP Server' -Type IPv4Address -MultiValued
}

$scopes = @(
    @{ Name = 'VLAN10-USERS';    Net = '10.0.10.0'; Start = '10.0.10.50'; End = '10.0.10.250'; Router = '10.0.10.1'; Lease = '8.00:00:00' },
    @{ Name = 'VLAN20-VOICE';    Net = '10.0.20.0'; Start = '10.0.20.50'; End = '10.0.20.250'; Router = '10.0.20.1'; Lease = '8.00:00:00' },
    @{ Name = 'VLAN30-GUEST';    Net = '10.0.30.0'; Start = '10.0.30.50'; End = '10.0.30.250'; Router = '10.0.30.1'; Lease = '0.04:00:00' },
    @{ Name = 'VLAN40-PRINTERS'; Net = '10.0.40.0'; Start = '10.0.40.50'; End = '10.0.40.100'; Router = '10.0.40.1'; Lease = '8.00:00:00' }
)
foreach ($s in $scopes) {
    if (-not (Get-DhcpServerv4Scope -ScopeId $s.Net -ErrorAction SilentlyContinue) -and
        $PSCmdlet.ShouldProcess($s.Name, "Create scope $($s.Start)-$($s.End)")) {
        Add-DhcpServerv4Scope -Name $s.Name -StartRange $s.Start -EndRange $s.End -SubnetMask 255.255.255.0 `
            -LeaseDuration ([TimeSpan]::Parse($s.Lease)) -State Active
        Set-DhcpServerv4OptionValue -ScopeId $s.Net -Router $s.Router
    }
}

if ($PSCmdlet.ShouldProcess('VLAN20-VOICE', "Option 150 = $VoiceTftpServer")) {
    Set-DhcpServerv4OptionValue -ScopeId 10.0.20.0 -OptionId 150 -Value $VoiceTftpServer
}
if ($PSCmdlet.ShouldProcess('VLAN30-GUEST', 'Remove domain suffix for guests')) {
    Set-DhcpServerv4OptionValue -ScopeId 10.0.30.0 -OptionId 15 -Value 'guest.invalid'
}
if (-not (Get-DhcpServerv4Reservation -ScopeId 10.0.40.0 -ErrorAction SilentlyContinue | Where-Object { $_.Name -eq 'PRN01' }) -and
    $PSCmdlet.ShouldProcess('PRN01', "Reserve 10.0.40.60 for $Prn01Mac")) {
    Add-DhcpServerv4Reservation -ScopeId 10.0.40.0 -IPAddress 10.0.40.60 -ClientId $Prn01Mac -Name 'PRN01' -Description 'Printer, MAB VLAN 40'
}

Get-DhcpServerv4Scope | Format-Table ScopeId, Name, StartRange, EndRange, LeaseDuration, State -AutoSize | Out-String | Write-Output
