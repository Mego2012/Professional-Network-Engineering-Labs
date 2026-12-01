<#
.SYNOPSIS
    Builds DC01 for project 04-enterprise-campus-network: AD DS forest, DNS and the
    Windows DHCP server that answers the relayed (ip helper-address) requests.

.DESCRIPTION
    Phase Promote    - static IP 10.0.100.10/24 (gateway = HSRP VIP 10.0.100.1),
                       installs AD-Domain-Services, DNS and DHCP roles, creates the
                       forest corp.example.com and reboots.
    Phase PostConfig - DNS forwarder, reverse zones, A records for the network
                       devices, DHCP authorisation in AD, the four DHCP scopes that
                       match the distribution switch SVIs (16-18, 24-26), a printer
                       reservation and the PDC emulator time source.

    Both HSRP distribution switches relay with their own SVI address as giaddr (.2 or .3),
    so each scope must contain the VLAN subnet the relayed request comes from - which
    is exactly the /24 of the VLAN. The default router option is the HSRP VIP (.1).

    Static review only - not executed on an emulator.

.PARAMETER Phase
    Promote or PostConfig.

.EXAMPLE
    .\Install-DC01.ps1 -Phase Promote -WhatIf

.EXAMPLE
    .\Install-DC01.ps1 -Phase PostConfig -Verbose
#>
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('Promote', 'PostConfig')]
    [string]$Phase,

    [string]$InterfaceAlias = 'Ethernet',
    [string]$DomainName = 'corp.example.com',
    [string]$NetbiosName = 'CORP',
    [string]$IPAddress = '10.0.100.10',
    [string]$Gateway = '10.0.100.1',
    [string]$Forwarder = '198.51.100.53'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# One entry per VLAN that has an "ip helper-address 10.0.100.10" on the HQ-DSW pairs.
$Scopes = @(
    @{ Vlan = 16; Name = 'USERS-B1';    Net = '10.0.16.0'; Dns = @('10.0.100.10'); Lease = '08:00:00' }
    @{ Vlan = 17; Name = 'VOICE-B1';    Net = '10.0.17.0'; Dns = @('10.0.100.10'); Lease = '08:00:00' }
    @{ Vlan = 18; Name = 'PRINTERS-B1'; Net = '10.0.18.0'; Dns = @('10.0.100.10'); Lease = '7.00:00:00' }
    @{ Vlan = 24; Name = 'USERS-B2';    Net = '10.0.24.0'; Dns = @('10.0.100.10'); Lease = '08:00:00' }
    @{ Vlan = 25; Name = 'VOICE-B2';    Net = '10.0.25.0'; Dns = @('10.0.100.10'); Lease = '08:00:00' }
    @{ Vlan = 26; Name = 'PRINTERS-B2'; Net = '10.0.26.0'; Dns = @('10.0.100.10'); Lease = '7.00:00:00' }
)

function Invoke-PromotePhase {
    $current = Get-NetIPAddress -InterfaceAlias $InterfaceAlias -AddressFamily IPv4 -ErrorAction SilentlyContinue |
        Where-Object { $_.IPAddress -eq $IPAddress }
    if (-not $current -and $PSCmdlet.ShouldProcess($InterfaceAlias, "Static $IPAddress/24 gw $Gateway")) {
        Set-NetIPInterface -InterfaceAlias $InterfaceAlias -Dhcp Disabled
        New-NetIPAddress -InterfaceAlias $InterfaceAlias -IPAddress $IPAddress -PrefixLength 24 -DefaultGateway $Gateway | Out-Null
        Set-DnsClientServerAddress -InterfaceAlias $InterfaceAlias -ServerAddresses '127.0.0.1'
    }
    if ($env:COMPUTERNAME -ne 'DC01' -and $PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Rename to DC01')) {
        Rename-Computer -NewName 'DC01' -Force
        Write-Warning 'Renamed - reboot and run -Phase Promote again.'
        return
    }
    if ($PSCmdlet.ShouldProcess('DC01', 'Install AD-Domain-Services, DNS, DHCP')) {
        Install-WindowsFeature AD-Domain-Services, DNS, DHCP -IncludeManagementTools | Out-Null
    }
    if ($PSCmdlet.ShouldProcess($DomainName, 'Create forest and reboot')) {
        $dsrm = Read-Host -Prompt 'DSRM password' -AsSecureString
        Install-ADDSForest -DomainName $DomainName -DomainNetbiosName $NetbiosName -InstallDns `
            -ForestMode WinThreshold -DomainMode WinThreshold -SafeModeAdministratorPassword $dsrm -Force
    }
}

function Invoke-PostConfigPhase {
    Import-Module DnsServer, DhcpServer

    if ($PSCmdlet.ShouldProcess('DNS', "Forwarder $Forwarder")) {
        Set-DnsServerForwarder -IPAddress $Forwarder -UseRootHint $false
    }
    foreach ($net in '10.0.16.0/24', '10.0.17.0/24', '10.0.18.0/24', '10.0.19.0/24', '10.0.24.0/24', '10.0.25.0/24', '10.0.26.0/24', '10.0.27.0/24', '10.0.100.0/24', '10.0.101.0/24') {
        $o = $net.Split('/')[0].Split('.')
        $zone = "$($o[2]).$($o[1]).$($o[0]).in-addr.arpa"
        if (-not (Get-DnsServerZone -Name $zone -ErrorAction SilentlyContinue) -and $PSCmdlet.ShouldProcess($zone, 'Create reverse zone')) {
            Add-DnsServerPrimaryZone -NetworkId $net -ReplicationScope Domain -DynamicUpdate Secure
        }
    }
    $hosts = [ordered]@{
        'hq-r1' = '10.0.0.1'; 'hq-core1' = '10.0.0.2'; 'hq-core2' = '10.0.0.3'
        'hq-dsw1' = '10.0.0.11'; 'hq-dsw2' = '10.0.0.12'; 'hq-dsw3' = '10.0.0.13'; 'hq-dsw4' = '10.0.0.14'
        'hq-sdsw1' = '10.0.0.21'; 'hq-sdsw2' = '10.0.0.22'
        'hq-asw1' = '10.0.19.11'; 'hq-asw2' = '10.0.19.12'; 'hq-asw3' = '10.0.27.13'; 'hq-asw4' = '10.0.27.14'
        'srv-mon01' = '10.0.100.20'; 'srv-app01' = '10.0.101.10'
    }
    foreach ($h in $hosts.Keys) {
        if (-not (Get-DnsServerResourceRecord -ZoneName $DomainName -Name $h -ErrorAction SilentlyContinue) -and
            $PSCmdlet.ShouldProcess("$h.$DomainName", "A $($hosts[$h])")) {
            Add-DnsServerResourceRecordA -ZoneName $DomainName -Name $h -IPv4Address $hosts[$h]
        }
    }

    if ($PSCmdlet.ShouldProcess('DHCP', 'Authorise DC01 in AD and create security groups')) {
        Add-DhcpServerInDC -DnsName "dc01.$DomainName" -IPAddress $IPAddress -ErrorAction SilentlyContinue
        Add-DhcpServerSecurityGroup -ErrorAction SilentlyContinue
        # Tell Server Manager the post-install wizard is done.
        Set-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\ServerManager\Roles\12' -Name ConfigurationState -Value 2
        Restart-Service DHCPServer
    }
    Set-DhcpServerv4DnsSetting -DynamicUpdates Always -DeleteDnsRRonLeaseExpiry $true

    foreach ($s in $Scopes) {
        $prefix = $s.Net.Substring(0, $s.Net.LastIndexOf('.'))
        if (-not (Get-DhcpServerv4Scope -ScopeId $s.Net -ErrorAction SilentlyContinue) -and
            $PSCmdlet.ShouldProcess("VLAN $($s.Vlan) $($s.Net)/24", 'Create DHCP scope .50-.254')) {
            Add-DhcpServerv4Scope -Name "VLAN$($s.Vlan)-$($s.Name)" -StartRange "$prefix.50" -EndRange "$prefix.254" `
                -SubnetMask 255.255.255.0 -LeaseDuration ([TimeSpan]::Parse($s.Lease)) -State Active
            Set-DhcpServerv4OptionValue -ScopeId $s.Net -Router "$prefix.1" -DnsServer $s.Dns -DnsDomain $DomainName
        }
    }

    # Printer B1-PRN1 always gets 10.0.18.50 (replace the MAC with the real one).
    # A reservation still produces a DHCP-snooping binding, so DAI and IP Source Guard accept it.
    if (-not (Get-DhcpServerv4Reservation -ScopeId 10.0.18.0 -ErrorAction SilentlyContinue) -and
        $PSCmdlet.ShouldProcess('B1-PRN1', 'Reserve 10.0.18.50')) {
        Add-DhcpServerv4Reservation -ScopeId 10.0.18.0 -IPAddress 10.0.18.50 -ClientId '00-50-79-66-68-18' -Name 'B1-PRN1'
    }

    if ($PSCmdlet.ShouldProcess('W32Time', 'PDC emulator syncs from HQ-R1 10.0.0.1')) {
        & w32tm.exe /config /manualpeerlist:'10.0.0.1,0x8' /syncfromflags:manual /reliable:yes /update | Out-Null
        Restart-Service W32Time
    }
    Write-Verbose 'Done. Verify: Get-DhcpServerv4Scope; Get-DhcpServerInDC; Resolve-DnsName www.example.net'
}

switch ($Phase) {
    'Promote' { Invoke-PromotePhase }
    'PostConfig' { Invoke-PostConfigPhase }
}
