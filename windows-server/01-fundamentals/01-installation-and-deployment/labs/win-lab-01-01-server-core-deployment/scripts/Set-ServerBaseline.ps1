<#
.SYNOPSIS
    Applies the lab post-installation baseline to a freshly installed Windows Server.

.DESCRIPTION
    Implements Task 2 of lab win-lab-01-01-server-core-deployment. Run locally on the
    target server (Server Core or Desktop Experience) in an elevated PowerShell session.
    The script:
      1. Assigns a static IPv4 address, prefix length and default gateway.
      2. Sets the DNS client server list.
      3. Sets the time zone.
      4. Sets the network profile to Private (workgroup lab only).
      5. Renames the computer (a restart is required afterwards).
    Every change is guarded by ShouldProcess, so -WhatIf shows the plan without
    touching the system.

.PARAMETER NewName
    NetBIOS computer name (1-15 characters, letters, digits and hyphens).

.PARAMETER InterfaceAlias
    Network adapter alias as shown by Get-NetAdapter (default 'Ethernet').

.PARAMETER IPAddress
    Static IPv4 address in the lab server range 10.0.100.0/24.

.PARAMETER PrefixLength
    Subnet prefix length (default 24).

.PARAMETER DefaultGateway
    IPv4 default gateway (default 10.0.100.1).

.PARAMETER DnsServer
    One or more DNS server addresses for the DNS client.

.PARAMETER TimeZoneId
    Windows time-zone ID as listed by Get-TimeZone -ListAvailable (default 'UTC').

.PARAMETER Restart
    Restart the computer at the end so the new name takes effect.

.EXAMPLE
    .\Set-ServerBaseline.ps1 -NewName SRV01 -IPAddress 10.0.100.20 -DnsServer 10.0.100.1 -WhatIf

.EXAMPLE
    .\Set-ServerBaseline.ps1 -NewName SRV01 -IPAddress 10.0.100.20 -DnsServer 10.0.100.1 -Restart

.NOTES
    Lab: win-lab-01-01-server-core-deployment. Validation status: static review.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^[A-Za-z0-9][A-Za-z0-9-]{0,14}$')]
    [string]$NewName,

    [ValidateNotNullOrEmpty()]
    [string]$InterfaceAlias = 'Ethernet',

    [Parameter(Mandatory)]
    [ValidateScript({ $_ -match '^10\.0\.100\.(\d{1,3})$' -and [int]$Matches[1] -ge 2 -and [int]$Matches[1] -le 254 })]
    [string]$IPAddress,

    [ValidateRange(8, 30)]
    [int]$PrefixLength = 24,

    [ValidateScript({ [System.Net.IPAddress]::TryParse($_, [ref]$null) })]
    [string]$DefaultGateway = '10.0.100.1',

    [Parameter(Mandatory)]
    [ValidateCount(1, 4)]
    [ValidateScript({ [System.Net.IPAddress]::TryParse($_, [ref]$null) })]
    [string[]]$DnsServer,

    [ValidateNotNullOrEmpty()]
    [string]$TimeZoneId = 'UTC',

    [switch]$Restart
)

$ErrorActionPreference = 'Stop'

$adapter = Get-NetAdapter -Name $InterfaceAlias
if ($adapter.Status -ne 'Up') {
    Write-Warning "Adapter '$InterfaceAlias' is $($adapter.Status). Connect it to the LAB-SW virtual switch first."
}

# 1. Static IPv4 address (remove DHCP-assigned or old static addresses first)
$current = Get-NetIPAddress -InterfaceAlias $InterfaceAlias -AddressFamily IPv4 -ErrorAction SilentlyContinue
if ($current.IPAddress -contains $IPAddress) {
    Write-Verbose "IPv4 address $IPAddress already configured on $InterfaceAlias."
}
elseif ($PSCmdlet.ShouldProcess($InterfaceAlias, "Set static IPv4 $IPAddress/$PrefixLength gw $DefaultGateway")) {
    Set-NetIPInterface -InterfaceAlias $InterfaceAlias -AddressFamily IPv4 -Dhcp Disabled
    $current | Remove-NetIPAddress -Confirm:$false -ErrorAction SilentlyContinue
    Get-NetRoute -InterfaceAlias $InterfaceAlias -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue |
        Remove-NetRoute -Confirm:$false
    New-NetIPAddress -InterfaceAlias $InterfaceAlias -IPAddress $IPAddress -PrefixLength $PrefixLength `
        -DefaultGateway $DefaultGateway | Out-Null
}

# 2. DNS client
if ($PSCmdlet.ShouldProcess($InterfaceAlias, "Set DNS servers $($DnsServer -join ', ')")) {
    Set-DnsClientServerAddress -InterfaceAlias $InterfaceAlias -ServerAddresses $DnsServer
}

# 3. Time zone
if ((Get-TimeZone).Id -ne $TimeZoneId -and $PSCmdlet.ShouldProcess($env:COMPUTERNAME, "Set time zone $TimeZoneId")) {
    Set-TimeZone -Id $TimeZoneId
}

# 4. Network profile (workgroup lab: Private so WinRM accepts remote subnets)
$netProfile = Get-NetConnectionProfile -InterfaceAlias $InterfaceAlias -ErrorAction SilentlyContinue
if ($netProfile -and $netProfile.NetworkCategory -eq 'Public' -and
    $PSCmdlet.ShouldProcess($InterfaceAlias, 'Change network category Public -> Private')) {
    Set-NetConnectionProfile -InterfaceAlias $InterfaceAlias -NetworkCategory Private
}

# 5. Computer name
if ($env:COMPUTERNAME -ne $NewName.ToUpperInvariant() -and
    $PSCmdlet.ShouldProcess($env:COMPUTERNAME, "Rename computer to $NewName")) {
    Rename-Computer -NewName $NewName -Force
    Write-Output "Computer renamed to $NewName - restart required."
}

Get-NetIPConfiguration -InterfaceAlias $InterfaceAlias |
    Select-Object InterfaceAlias,
        @{ Name = 'IPv4'; Expression = { $_.IPv4Address.IPAddress } },
        @{ Name = 'Gateway'; Expression = { $_.IPv4DefaultGateway.NextHop } },
        @{ Name = 'DNS'; Expression = { $_.DNSServer.ServerAddresses -join ',' } }

if ($Restart -and $PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Restart computer')) {
    Restart-Computer -Force
}
