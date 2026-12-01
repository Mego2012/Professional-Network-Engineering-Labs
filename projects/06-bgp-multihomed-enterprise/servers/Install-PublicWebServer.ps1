<#
.SYNOPSIS
    Builds SRV-WEB01, the public web server of project 06-bgp-multihomed-enterprise.

.DESCRIPTION
    Configures a Windows Server 2022 host on VLAN 100 (10.0.100.10/24) that is
    published to the Internet as 198.51.100.10 by static NAT on both HQ-R1 and
    HQ-R2. The script:
      - renames the computer (optional) and sets the static IPv4 address,
        gateway and DNS client settings;
      - installs IIS (Web-Server, management console) and writes a health page
        that identifies the server, so failover tests can fetch it;
      - restricts inbound traffic with Windows Defender Firewall: HTTP/HTTPS from
        anywhere, ICMP echo and RDP only from the management VLAN 10.0.99.0/24.

    No credentials are needed. Static review only - not executed on an emulator.

.PARAMETER InterfaceAlias
    Adapter connected to HQ-CSW1 Gi1/1.

.PARAMETER IPAddress
    Private (inside local) address. Must match the static NAT on HQ-R1/HQ-R2.

.PARAMETER ManagementSubnet
    Source subnet allowed to RDP and ping the server.

.EXAMPLE
    .\Install-PublicWebServer.ps1 -WhatIf
    Shows every change without applying it.

.EXAMPLE
    .\Install-PublicWebServer.ps1 -NewComputerName SRV-WEB01 -Verbose
#>
#Requires -Version 5.1
#Requires -RunAsAdministrator
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [ValidateNotNullOrEmpty()]
    [string]$InterfaceAlias = 'Ethernet',

    [ValidatePattern('^\d{1,3}(\.\d{1,3}){3}$')]
    [string]$IPAddress = '10.0.100.10',

    [ValidateRange(8, 30)]
    [int]$PrefixLength = 24,

    [ValidatePattern('^\d{1,3}(\.\d{1,3}){3}$')]
    [string]$DefaultGateway = '10.0.100.1',

    # The lab has no internal DNS; pass resolvers here when the design adds them.
    [string[]]$DnsServer = @(),

    [ValidatePattern('^\d{1,3}(\.\d{1,3}){3}/\d{1,2}$')]
    [string]$ManagementSubnet = '10.0.99.0/24',

    [ValidatePattern('^[A-Za-z0-9-]{1,15}$')]
    [string]$NewComputerName
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# 1. Addressing --------------------------------------------------------------
$adapter = Get-NetAdapter -Name $InterfaceAlias
$existing = Get-NetIPAddress -InterfaceIndex $adapter.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue |
    Where-Object { $_.IPAddress -eq $IPAddress }

if (-not $existing -and $PSCmdlet.ShouldProcess($InterfaceAlias, "Set static IPv4 $IPAddress/$PrefixLength gw $DefaultGateway")) {
    Set-NetIPInterface -InterfaceIndex $adapter.ifIndex -Dhcp Disabled
    Get-NetIPAddress -InterfaceIndex $adapter.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue |
        Remove-NetIPAddress -Confirm:$false
    Get-NetRoute -InterfaceIndex $adapter.ifIndex -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue |
        Remove-NetRoute -Confirm:$false
    New-NetIPAddress -InterfaceIndex $adapter.ifIndex -IPAddress $IPAddress -PrefixLength $PrefixLength `
        -DefaultGateway $DefaultGateway | Out-Null
}
if ($DnsServer.Count -gt 0 -and $PSCmdlet.ShouldProcess($InterfaceAlias, "Set DNS servers $($DnsServer -join ', ')")) {
    Set-DnsClientServerAddress -InterfaceIndex $adapter.ifIndex -ServerAddresses $DnsServer
}

# 2. IIS ---------------------------------------------------------------------
$features = 'Web-Server', 'Web-Mgmt-Console', 'Web-Http-Logging'
foreach ($feature in $features) {
    if (-not (Get-WindowsFeature -Name $feature).Installed -and
        $PSCmdlet.ShouldProcess($feature, 'Install Windows feature')) {
        Install-WindowsFeature -Name $feature | Out-Null
    }
}

$healthPath = 'C:\inetpub\wwwroot\health.html'
$body = @"
<!doctype html>
<html><head><title>CORP public web</title></head>
<body><h1>SRV-WEB01 OK</h1><p>Inside local $IPAddress - inside global 198.51.100.10</p></body></html>
"@
if ($PSCmdlet.ShouldProcess($healthPath, 'Write health page')) {
    Set-Content -Path $healthPath -Value $body -Encoding UTF8
}

# 3. Host firewall -----------------------------------------------------------
$rules = @(
    @{ Name = 'CORP-WEB-HTTP-IN';  DisplayName = 'CORP Web HTTP in';  Protocol = 'TCP'; LocalPort = '80';  RemoteAddress = 'Any' },
    @{ Name = 'CORP-WEB-HTTPS-IN'; DisplayName = 'CORP Web HTTPS in'; Protocol = 'TCP'; LocalPort = '443'; RemoteAddress = 'Any' },
    @{ Name = 'CORP-RDP-MGMT-IN';  DisplayName = 'CORP RDP from MGMT'; Protocol = 'TCP'; LocalPort = '3389'; RemoteAddress = $ManagementSubnet }
)
foreach ($rule in $rules) {
    if (-not (Get-NetFirewallRule -Name $rule.Name -ErrorAction SilentlyContinue) -and
        $PSCmdlet.ShouldProcess($rule.Name, 'Create firewall rule')) {
        New-NetFirewallRule -Name $rule.Name -DisplayName $rule.DisplayName -Direction Inbound -Action Allow `
            -Protocol $rule.Protocol -LocalPort $rule.LocalPort -RemoteAddress $rule.RemoteAddress -Profile Any | Out-Null
    }
}
if (-not (Get-NetFirewallRule -Name 'CORP-ICMP-MGMT-IN' -ErrorAction SilentlyContinue) -and
    $PSCmdlet.ShouldProcess('CORP-ICMP-MGMT-IN', 'Create firewall rule')) {
    New-NetFirewallRule -Name 'CORP-ICMP-MGMT-IN' -DisplayName 'CORP ICMP echo from MGMT' -Direction Inbound `
        -Action Allow -Protocol ICMPv4 -IcmpType 8 -RemoteAddress $ManagementSubnet -Profile Any | Out-Null
}

# 4. Rename last (requires reboot) ------------------------------------------
if ($NewComputerName -and $env:COMPUTERNAME -ne $NewComputerName -and
    $PSCmdlet.ShouldProcess($env:COMPUTERNAME, "Rename computer to $NewComputerName")) {
    Rename-Computer -NewName $NewComputerName -Force
    Write-Warning 'Computer renamed - reboot required.'
}

Write-Verbose 'SRV-WEB01 build complete. Verify with: Invoke-WebRequest http://198.51.100.10/health.html from INET.'
