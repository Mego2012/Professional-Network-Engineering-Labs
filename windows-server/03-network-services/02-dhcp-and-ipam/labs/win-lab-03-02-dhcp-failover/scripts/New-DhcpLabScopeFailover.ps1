#Requires -Version 5.1
#Requires -RunAsAdministrator
#Requires -Modules DhcpServer
<#
.SYNOPSIS
    Creates the VLAN 10 scope and a load-balance failover relationship.

.DESCRIPTION
    Run on SRV-DHCP01 after Install-DhcpLabServer.ps1 has run on both partners.
    Creates scope VLAN10-USERS with an exclusion range, router option, a printer
    reservation, then creates failover relationship DHCP01-DHCP02 (50/50 load
    balance by default, or hot standby with -HotStandby). The shared secret is
    read with Read-Host -AsSecureString; Add-DhcpServerv4Failover only accepts a
    string, so it is decoded in memory and the unmanaged copy is zeroed.

.PARAMETER PartnerServer
    FQDN of the failover partner.

.PARAMETER ScopeId
    Network ID of the scope. Default 10.0.10.0.

.PARAMETER Router
    Default gateway for option 003. Default 10.0.10.1.

.PARAMETER LoadBalancePercent
    Percentage served by this server in load-balance mode.

.PARAMETER HotStandby
    Create a hot-standby relationship (this server active, 5 % reserve) instead.

.EXAMPLE
    .\New-DhcpLabScopeFailover.ps1 -PartnerServer srv-dhcp02.corp.example.com -WhatIf

.NOTES
    Lab: win-lab-03-02-dhcp-failover. Static review only.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^[a-z0-9.-]+$')]
    [string]$PartnerServer,

    [ipaddress]$ScopeId = '10.0.10.0',

    [ipaddress]$Router = '10.0.10.1',

    [ValidateRange(1, 99)]
    [int]$LoadBalancePercent = 50,

    [switch]$HotStandby
)

$ErrorActionPreference = 'Stop'
$scopeName = 'VLAN10-USERS'
$relationship = 'DHCP01-DHCP02'
$prefix = ($ScopeId.IPAddressToString -split '\.')[0..2] -join '.'

if (-not (Get-DhcpServerv4Scope -ScopeId $ScopeId -ErrorAction SilentlyContinue)) {
    if ($PSCmdlet.ShouldProcess($scopeName, "Create scope $prefix.1-$prefix.254")) {
        Add-DhcpServerv4Scope -Name $scopeName -StartRange "$prefix.1" -EndRange "$prefix.254" `
            -SubnetMask 255.255.255.0 -LeaseDuration ([timespan]'8.00:00:00') -State Active
        Add-DhcpServerv4ExclusionRange -ScopeId $ScopeId -StartRange "$prefix.1" -EndRange "$prefix.49"
    }
}

if ($PSCmdlet.ShouldProcess($scopeName, "Set option 003 Router $Router")) {
    Set-DhcpServerv4OptionValue -ScopeId $ScopeId -Router $Router
}

if (-not (Get-DhcpServerv4Reservation -ScopeId $ScopeId -ErrorAction SilentlyContinue |
        Where-Object IPAddress -eq "$prefix.60")) {
    if ($PSCmdlet.ShouldProcess('PRN-FLOOR1', "Reserve $prefix.60")) {
        Add-DhcpServerv4Reservation -ScopeId $ScopeId -IPAddress "$prefix.60" -ClientId '00-15-5D-0A-0A-60' `
            -Name 'PRN-FLOOR1' -Description 'Floor 1 printer'
    }
}

if (Get-DhcpServerv4Failover -Name $relationship -ErrorAction SilentlyContinue) {
    Write-Verbose "Failover relationship $relationship exists; replicating scope configuration."
    if ($PSCmdlet.ShouldProcess($relationship, 'Replicate scope configuration to partner')) {
        Invoke-DhcpServerv4FailoverReplication -Name $relationship -Force
    }
}
elseif ($PSCmdlet.ShouldProcess($relationship, "Create failover with $PartnerServer")) {
    $secure = Read-Host -AsSecureString -Prompt 'Failover shared secret'
    $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
    try {
        $common = @{
            Name              = $relationship
            PartnerServer     = $PartnerServer
            ScopeId           = $ScopeId
            MaxClientLeadTime = [timespan]'01:00:00'
            SharedSecret      = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr)
        }
        if ($HotStandby) {
            Add-DhcpServerv4Failover @common -ServerRole Active -ReservePercent 5
        }
        else {
            Add-DhcpServerv4Failover @common -LoadBalancePercent $LoadBalancePercent `
                -AutoStateTransition $true -StateSwitchInterval ([timespan]'00:30:00')
        }
    }
    finally {
        [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)
        Remove-Variable -Name common -ErrorAction SilentlyContinue
    }
}

Get-DhcpServerv4Failover | Format-List Name, PartnerServer, Mode, LoadBalancePercent, State, ScopeId
