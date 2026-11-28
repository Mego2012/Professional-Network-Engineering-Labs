<#
.SYNOPSIS
    Prepares a server to become a domain controller (IP, DNS client, name, AD DS binaries).

.DESCRIPTION
    Implements Task 1 of lab win-lab-02-01-first-domain-controller. Run locally and
    elevated on DC01 and DC02 before promotion. The script:
      1. Sets a static IPv4 address and gateway on the lab adapter.
      2. Sets the DNS client list. For the FIRST DC use its own address plus loopback
         (it will host DNS); for additional DCs point to an existing DC first.
      3. Renames the computer if needed.
      4. Installs the AD-Domain-Services role with management tools (no promotion).
    A restart is required after renaming; use -Restart.

.PARAMETER NewName
    Final DC name, e.g. DC01 or DC02. Rename BEFORE promotion.

.PARAMETER IPAddress
    Static address in 10.0.100.0/24 (DC01 = 10.0.100.10, DC02 = 10.0.100.11).

.PARAMETER DnsServer
    Ordered DNS server list. DC01: 10.0.100.10,127.0.0.1. DC02: 10.0.100.10,127.0.0.1.

.PARAMETER InterfaceAlias
    Adapter alias (default 'Ethernet').

.PARAMETER Restart
    Restart at the end so the new name is effective.

.EXAMPLE
    .\Initialize-DomainControllerHost.ps1 -NewName DC01 -IPAddress 10.0.100.10 -DnsServer 10.0.100.10, 127.0.0.1 -WhatIf

.EXAMPLE
    .\Initialize-DomainControllerHost.ps1 -NewName DC02 -IPAddress 10.0.100.11 -DnsServer 10.0.100.10, 127.0.0.1 -Restart

.NOTES
    Lab: win-lab-02-01-first-domain-controller. Validation status: static review.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^DC\d{2}$')]
    [string]$NewName,

    [Parameter(Mandatory)]
    [ValidatePattern('^10\.0\.100\.(1\d|[2-9])$')]
    [string]$IPAddress,

    [Parameter(Mandatory)]
    [ValidateCount(1, 3)]
    [ValidateScript({ [System.Net.IPAddress]::TryParse($_, [ref]$null) })]
    [string[]]$DnsServer,

    [ValidateNotNullOrEmpty()]
    [string]$InterfaceAlias = 'Ethernet',

    [switch]$Restart
)

$ErrorActionPreference = 'Stop'

# Guard against the classic mistake: a DC using a public/ISP resolver.
$nonLab = $DnsServer | Where-Object { $_ -notlike '10.*' -and $_ -ne '127.0.0.1' }
if ($nonLab) {
    throw "DNS server(s) $($nonLab -join ', ') are not AD DNS servers. Configure external resolvers as DNS forwarders, not on the DC's NIC."
}

$existing = Get-NetIPAddress -InterfaceAlias $InterfaceAlias -AddressFamily IPv4 -ErrorAction SilentlyContinue
if ($existing.IPAddress -notcontains $IPAddress -and
    $PSCmdlet.ShouldProcess($InterfaceAlias, "Static IPv4 $IPAddress/24, gateway 10.0.100.1")) {
    Set-NetIPInterface -InterfaceAlias $InterfaceAlias -AddressFamily IPv4 -Dhcp Disabled
    $existing | Remove-NetIPAddress -Confirm:$false -ErrorAction SilentlyContinue
    Get-NetRoute -InterfaceAlias $InterfaceAlias -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue |
        Remove-NetRoute -Confirm:$false
    New-NetIPAddress -InterfaceAlias $InterfaceAlias -IPAddress $IPAddress -PrefixLength 24 -DefaultGateway 10.0.100.1 | Out-Null
}

if ($PSCmdlet.ShouldProcess($InterfaceAlias, "DNS client servers $($DnsServer -join ', ')")) {
    Set-DnsClientServerAddress -InterfaceAlias $InterfaceAlias -ServerAddresses $DnsServer
}

if ($env:COMPUTERNAME -ne $NewName -and $PSCmdlet.ShouldProcess($env:COMPUTERNAME, "Rename to $NewName")) {
    Rename-Computer -NewName $NewName -Force
}

if (-not (Get-WindowsFeature -Name AD-Domain-Services).Installed -and
    $PSCmdlet.ShouldProcess('AD-Domain-Services', 'Install role binaries and tools')) {
    Install-WindowsFeature -Name AD-Domain-Services -IncludeManagementTools | Select-Object Success, RestartNeeded
}

Get-DnsClientServerAddress -InterfaceAlias $InterfaceAlias -AddressFamily IPv4 |
    Select-Object InterfaceAlias, ServerAddresses

if ($Restart -and $PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Restart')) {
    Restart-Computer -Force
}
