<#
.SYNOPSIS
    Installs DHCP on DC01 and DC02, creates the scopes once on DC01 and builds a
    load-balance failover relationship (project 10-complete-enterprise-infrastructure).

.DESCRIPTION
    Scopes (created on -PrimaryServer only, then replicated by the failover relationship):
        10.0.10.0/24  HQ-USERS   .50-.250  gateway 10.0.10.1 (HSRP VIP, DSW1 active)
        10.0.20.0/24  HQ-VOICE   .50-.250  gateway 10.0.20.1 (HSRP VIP, DSW2 active)
        10.0.30.0/24  HQ-GUEST   .50-.250  gateway 10.0.30.1, 4-hour leases
        10.1.10.0/24  BR1-USERS  .50-.250  gateway 10.1.10.1 (relayed over DMVPN)
        10.1.20.0/24  BR1-VOICE  .50-.250
        10.2.10.0/24  BR2-USERS  .50-.250
        10.2.20.0/24  BR2-VOICE  .50-.250
    Branch leases are 8 days so a DMVPN outage of a few days does not leave clients without addresses.
    Failover: DHCP-FO-HQ, LoadBalance 50/50, MCLT 1 h, state switchover 60 min,
    message authentication with a shared secret read through Read-Host -AsSecureString.
    The relay agents (HQ-DSW1/HQ-DSW2 SVIs, BR1-R1/BR2-R1 subinterfaces) list BOTH servers with
    ip helper-address, so each DISCOVER reaches both partners; the load-balance hash on
    the client MAC decides which one answers.

    Run on DC01 as a member of Domain Admins (DHCP authorisation writes to the
    configuration partition).

    Static review only - not executed on an emulator.

.EXAMPLE
    .\Set-DhcpFailover.ps1 -WhatIf

.EXAMPLE
    .\Set-DhcpFailover.ps1 -PartnerServer dc02.corp.example.com -Verbose
#>
#Requires -Version 5.1
#Requires -RunAsAdministrator
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
param(
    [ValidateNotNullOrEmpty()][string]$PrimaryServer = 'dc01.corp.example.com',
    [ValidateNotNullOrEmpty()][string]$PartnerServer = 'dc02.corp.example.com',
    [ValidateNotNullOrEmpty()][hashtable]$ServerAddress = @{ 'dc01.corp.example.com' = '10.0.100.11'; 'dc02.corp.example.com' = '10.0.100.12' },
    [ValidateNotNullOrEmpty()][string]$DomainName = 'corp.example.com',
    [ValidateNotNullOrEmpty()][string[]]$DnsServers = @('10.0.100.11', '10.0.100.12'),
    [ValidateNotNullOrEmpty()][string]$RelationshipName = 'DHCP-FO-HQ'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module DhcpServer

foreach ($server in $PrimaryServer, $PartnerServer) {
    if ($PSCmdlet.ShouldProcess($server, 'Install DHCP role, security groups, authorise in AD')) {
        Invoke-Command -ComputerName $server -ScriptBlock {
            Install-WindowsFeature -Name DHCP -IncludeManagementTools | Out-Null
            Add-DhcpServerSecurityGroup
            Restart-Service -Name DHCPServer
            Set-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\ServerManager\Roles\12' -Name 'ConfigurationState' -Value 2
        }
        if (-not (Get-DhcpServerInDC | Where-Object { $_.DnsName -eq $server })) {
            Add-DhcpServerInDC -DnsName $server -IPAddress $ServerAddress[$server]
        }
    }
}

$scopes = @(
    @{ Id = '10.0.10.0'; Name = 'HQ-USERS'; Start = '10.0.10.50'; End = '10.0.10.250'; Router = '10.0.10.1' },
    @{ Id = '10.0.20.0'; Name = 'HQ-VOICE'; Start = '10.0.20.50'; End = '10.0.20.250'; Router = '10.0.20.1' },
    @{ Id = '10.0.30.0'; Name = 'HQ-GUEST'; Start = '10.0.30.50'; End = '10.0.30.250'; Router = '10.0.30.1' },
    @{ Id = '10.1.10.0'; Name = 'BR1-USERS'; Start = '10.1.10.50'; End = '10.1.10.250'; Router = '10.1.10.1' },
    @{ Id = '10.1.20.0'; Name = 'BR1-VOICE'; Start = '10.1.20.50'; End = '10.1.20.250'; Router = '10.1.20.1' },
    @{ Id = '10.2.10.0'; Name = 'BR2-USERS'; Start = '10.2.10.50'; End = '10.2.10.250'; Router = '10.2.10.1' },
    @{ Id = '10.2.20.0'; Name = 'BR2-VOICE'; Start = '10.2.20.50'; End = '10.2.20.250'; Router = '10.2.20.1' }
)
foreach ($s in $scopes) {
    if (-not (Get-DhcpServerv4Scope -ComputerName $PrimaryServer -ScopeId $s.Id -ErrorAction SilentlyContinue) -and
        $PSCmdlet.ShouldProcess("$PrimaryServer $($s.Name)", "Create scope $($s.Start)-$($s.End)")) {
        Add-DhcpServerv4Scope -ComputerName $PrimaryServer -Name $s.Name -StartRange $s.Start -EndRange $s.End `
            -SubnetMask 255.255.255.0 -LeaseDuration 8.00:00:00 -State Active
        Set-DhcpServerv4OptionValue -ComputerName $PrimaryServer -ScopeId $s.Id -Router $s.Router
    }
}
if ($PSCmdlet.ShouldProcess('HQ-GUEST', '4-hour lease')) {
    Set-DhcpServerv4Scope -ComputerName $PrimaryServer -ScopeId 10.0.30.0 -LeaseDuration 0.04:00:00
}
if ($PSCmdlet.ShouldProcess($PrimaryServer, 'Server options 6 and 15')) {
    Set-DhcpServerv4OptionValue -ComputerName $PrimaryServer -DnsServer $DnsServers -DnsDomain $DomainName
}

$existing = Get-DhcpServerv4Failover -ComputerName $PrimaryServer -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -eq $RelationshipName }
if (-not $existing) {
    $secret = Read-Host -Prompt 'Failover message-authentication shared secret' -AsSecureString
    $plain = [System.Net.NetworkCredential]::new('', $secret).Password
    try {
        if ($PSCmdlet.ShouldProcess($RelationshipName, "Create load-balance failover $PrimaryServer <-> $PartnerServer")) {
            Add-DhcpServerv4Failover -ComputerName $PrimaryServer -Name $RelationshipName -PartnerServer $PartnerServer `
                -ScopeId ($scopes | ForEach-Object { $_.Id }) -LoadBalancePercent 50 -MaxClientLeadTime 01:00:00 `
                -AutoStateTransition $true -StateSwitchInterval 01:00:00 -SharedSecret $plain
        }
    }
    finally { $plain = $null }
}
elseif ($PSCmdlet.ShouldProcess($RelationshipName, 'Replicate scope configuration to partner')) {
    Invoke-DhcpServerv4FailoverReplication -ComputerName $PrimaryServer -Name $RelationshipName -Force | Out-Null
}

Get-DhcpServerv4Failover -ComputerName $PrimaryServer |
    Select-Object Name, PartnerServer, Mode, LoadBalancePercent, State, ScopeId | Format-List | Out-String | Write-Output
