#Requires -Version 5.1
#Requires -RunAsAdministrator
#Requires -Modules DhcpServer
<#
.SYNOPSIS
    Builds the multi-scope DHCPv4/DHCPv6 design of lab 03-02-02 on SRV-DHCP01.

.DESCRIPTION
    Creates option 150, server options, conflict detection, scopes USERS-A/USERS-B in superscope
    USERS-FLOOR1, VOICE with the IP-Phones policy (MAC OUI, IP range, option 150), PRINTERS with a
    reservation, the Corp-Windows vendor-class policy, DNS name protection and a stateful DHCPv6
    scope. Idempotent where possible; every change honours -WhatIf.

.PARAMETER PrinterMac
    MAC (client ID) of PRN01 in the form 00-50-79-66-68-02.

.PARAMETER PhoneOui
    MAC prefix matched by the IP-Phones policy (default 005079 = VPCS).

.PARAMETER TftpServer
    Value for option 150 (default 10.0.100.60).

.EXAMPLE
    .\New-DhcpLabMultiScope.ps1 -PrinterMac '00-50-79-66-68-02' -WhatIf

.NOTES
    Lab: win-lab-03-02-02-dhcp-multiscope-policies-ipv6. Static review only - not executed on an emulator.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^([0-9A-Fa-f]{2}-){5}[0-9A-Fa-f]{2}$')]
    [string]$PrinterMac,

    [ValidatePattern('^[0-9A-Fa-f]{6}$')]
    [string]$PhoneOui = '005079',

    [ipaddress]$TftpServer = '10.0.100.60'
)

$ErrorActionPreference = 'Stop'
$mask = '255.255.255.0'

# 1. Option 150 and server-level settings ------------------------------------------------
if (-not (Get-DhcpServerv4OptionDefinition -OptionId 150 -ErrorAction SilentlyContinue)) {
    if ($PSCmdlet.ShouldProcess('Option 150', 'Define TFTP Server (IPv4, multi-valued)')) {
        Add-DhcpServerv4OptionDefinition -OptionId 150 -Name 'TFTP Server' -Type IPv4Address -MultiValued `
            -Description 'Cisco IP phone TFTP server'
    }
}
if ($PSCmdlet.ShouldProcess('Server options', '006 = 10.0.100.10, 015 = corp.example.com; conflict detection 2')) {
    Set-DhcpServerv4OptionValue -DnsServer 10.0.100.10 -DnsDomain 'corp.example.com' -Force
    Set-DhcpServerSetting -ConflictDetectionAttempts 2
}

# 2. IPv4 scopes -------------------------------------------------------------------------
$scopes = @(
    @{ Id = '10.0.10.0'; Name = 'USERS-A'; Start = '10.0.10.1'; End = '10.0.10.254'; ExS = '10.0.10.1'; ExE = '10.0.10.49'; Lease = '1.00:00:00'; Gw = '10.0.10.1' },
    @{ Id = '10.0.11.0'; Name = 'USERS-B'; Start = '10.0.11.1'; End = '10.0.11.254'; ExS = '10.0.11.1'; ExE = '10.0.11.9'; Lease = '1.00:00:00'; Gw = '10.0.11.1' },
    @{ Id = '10.0.20.0'; Name = 'VOICE'; Start = '10.0.20.10'; End = '10.0.20.250'; ExS = $null; ExE = $null; Lease = '8.00:00:00'; Gw = '10.0.20.1' },
    @{ Id = '10.0.40.0'; Name = 'PRINTERS'; Start = '10.0.40.10'; End = '10.0.40.100'; ExS = $null; ExE = $null; Lease = '30.00:00:00'; Gw = '10.0.40.1' }
)
foreach ($s in $scopes) {
    if (-not (Get-DhcpServerv4Scope -ScopeId $s.Id -ErrorAction SilentlyContinue)) {
        if ($PSCmdlet.ShouldProcess($s.Name, "Create scope $($s.Start)-$($s.End)")) {
            Add-DhcpServerv4Scope -Name $s.Name -StartRange $s.Start -EndRange $s.End -SubnetMask $mask `
                -LeaseDuration ([timespan]$s.Lease) -State Active
            if ($s.ExS) { Add-DhcpServerv4ExclusionRange -ScopeId $s.Id -StartRange $s.ExS -EndRange $s.ExE }
            Set-DhcpServerv4OptionValue -ScopeId $s.Id -Router $s.Gw
        }
    }
}
if (-not (Get-DhcpServerv4Superscope -ErrorAction SilentlyContinue | Where-Object SuperscopeName -eq 'USERS-FLOOR1')) {
    if ($PSCmdlet.ShouldProcess('USERS-FLOOR1', 'Create superscope 10.0.10.0 + 10.0.11.0')) {
        Add-DhcpServerv4Superscope -SuperscopeName 'USERS-FLOOR1' -ScopeId 10.0.10.0, 10.0.11.0
    }
}

# 3. Policies ----------------------------------------------------------------------------
foreach ($id in '10.0.10.0', '10.0.11.0') {
    if (-not (Get-DhcpServerv4Policy -ScopeId $id -ErrorAction SilentlyContinue | Where-Object Name -eq 'Corp-Windows')) {
        if ($PSCmdlet.ShouldProcess("Corp-Windows on $id", 'Vendor class MSFT 5.0 -> 8-day lease, option 015')) {
            Add-DhcpServerv4Policy -Name 'Corp-Windows' -ScopeId $id -Condition OR `
                -VendorClass 'EQ,Microsoft Windows 2000 Options' -LeaseDuration ([timespan]'8.00:00:00')
            Set-DhcpServerv4OptionValue -ScopeId $id -PolicyName 'Corp-Windows' -OptionId 15 -Value 'corp.example.com'
        }
    }
    if ($PSCmdlet.ShouldProcess($id, 'DNS name protection, always update, delete on expiry')) {
        Set-DhcpServerv4DnsSetting -ScopeId $id -NameProtection $true -DynamicUpdates Always -DeleteDnsRROnLeaseExpiry $true
    }
}
if (-not (Get-DhcpServerv4Policy -ScopeId 10.0.20.0 -ErrorAction SilentlyContinue | Where-Object Name -eq 'IP-Phones')) {
    if ($PSCmdlet.ShouldProcess('IP-Phones on 10.0.20.0', "MAC $PhoneOui* -> .100-.199, option 150 = $TftpServer")) {
        Add-DhcpServerv4Policy -Name 'IP-Phones' -ScopeId 10.0.20.0 -Condition OR -MacAddress "EQ,$PhoneOui*"
        Add-DhcpServerv4PolicyIPRange -ScopeId 10.0.20.0 -Name 'IP-Phones' -StartRange 10.0.20.100 -EndRange 10.0.20.199
        Set-DhcpServerv4OptionValue -ScopeId 10.0.20.0 -PolicyName 'IP-Phones' -OptionId 150 -Value $TftpServer.IPAddressToString
    }
}

# 4. Reservation -------------------------------------------------------------------------
if (-not (Get-DhcpServerv4Reservation -ScopeId 10.0.40.0 -ErrorAction SilentlyContinue | Where-Object IPAddress -eq '10.0.40.20')) {
    if ($PSCmdlet.ShouldProcess('PRN01', "Reserve 10.0.40.20 for $PrinterMac")) {
        Add-DhcpServerv4Reservation -ScopeId 10.0.40.0 -IPAddress 10.0.40.20 -ClientId $PrinterMac -Name 'PRN01' `
            -Description 'Floor 1 printer' -Type Dhcp
    }
}

# 5. DHCPv6 ------------------------------------------------------------------------------
$prefix = '2001:db8:0:10::'
if (-not (Get-DhcpServerv6Scope -Prefix $prefix -ErrorAction SilentlyContinue)) {
    if ($PSCmdlet.ShouldProcess("$prefix/64", 'Create stateful DHCPv6 scope (::1000-::1fff usable)')) {
        Add-DhcpServerv6Scope -Prefix $prefix -Name 'USERS-v6' -PreferredLifeTime ([timespan]'04:00:00') `
            -ValidLifeTime ([timespan]'08:00:00') -State Active
        Add-DhcpServerv6ExclusionRange -Prefix $prefix -StartRange '2001:db8:0:10::1' -EndRange '2001:db8:0:10::fff'
        Add-DhcpServerv6ExclusionRange -Prefix $prefix -StartRange '2001:db8:0:10::2000' -EndRange '2001:db8:0:10:ffff:ffff:ffff:ffff'
        Set-DhcpServerv6OptionValue -Prefix $prefix -DnsServer '2001:db8:0:100::10' -DomainSearchList 'corp.example.com'
    }
}

Get-DhcpServerv4Scope | Format-Table ScopeId, Name, StartRange, EndRange, LeaseDuration, State -AutoSize
Get-DhcpServerv6Scope | Format-Table Prefix, Name, State -AutoSize
