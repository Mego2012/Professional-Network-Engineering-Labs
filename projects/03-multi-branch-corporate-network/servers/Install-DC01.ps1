<#
.SYNOPSIS
    Builds DC01, the centralised HQ server of project 03-multi-branch-corporate-network:
    AD DS + DNS for all sites, AD Sites and Services for HQ/BR1/BR2, and DHCP for the
    HQ VLANs only (branches run survivable DHCP on their routers).

.DESCRIPTION
    Phase Promote    - static IP 10.0.100.10/24 (gateway HQ-CSW1 Vlan100 10.0.100.1),
                       AD-Domain-Services + DNS + DHCP roles, new forest corp.example.com.
    Phase PostConfig - DNS forwarder to the ISP resolver, reverse zones for every site,
                       A records for all routers and switches, AD sites HQ/BR1/BR2 with
                       their subnets and a site link with a 15-minute replication interval,
                       DHCP authorisation and HQ scopes (VLAN 10 and 20), time source.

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
    [string]$Forwarder = '192.0.2.53'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$Sites = [ordered]@{
    'HQ'  = @('10.0.0.0/16')
    'BR1' = @('10.1.0.0/16')
    'BR2' = @('10.2.0.0/16')
}

$DeviceRecords = [ordered]@{
    'hq-r1' = '10.0.0.1'; 'hq-csw1' = '10.0.0.2'; 'hq-asw1' = '10.0.99.11'
    'br1-r1' = '10.1.0.1'; 'br1-sw1' = '10.1.99.11'
    'br2-r1' = '10.2.0.1'; 'br2-sw1' = '10.2.99.11'
}

function Invoke-PromotePhase {
    if (-not (Get-NetIPAddress -IPAddress '10.0.100.10' -ErrorAction SilentlyContinue) -and
        $PSCmdlet.ShouldProcess($InterfaceAlias, 'Static 10.0.100.10/24 gw 10.0.100.1')) {
        Set-NetIPInterface -InterfaceAlias $InterfaceAlias -Dhcp Disabled
        New-NetIPAddress -InterfaceAlias $InterfaceAlias -IPAddress 10.0.100.10 -PrefixLength 24 -DefaultGateway 10.0.100.1 | Out-Null
        Set-DnsClientServerAddress -InterfaceAlias $InterfaceAlias -ServerAddresses '127.0.0.1'
    }
    if ($env:COMPUTERNAME -ne 'DC01' -and $PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Rename to DC01')) {
        Rename-Computer -NewName 'DC01' -Force
        Write-Warning 'Renamed - reboot and run -Phase Promote again.'
        return
    }
    if ($PSCmdlet.ShouldProcess('DC01', 'Install AD DS, DNS, DHCP')) {
        Install-WindowsFeature AD-Domain-Services, DNS, DHCP -IncludeManagementTools | Out-Null
    }
    if ($PSCmdlet.ShouldProcess($DomainName, 'Create forest and reboot')) {
        $dsrm = Read-Host -Prompt 'DSRM password' -AsSecureString
        Install-ADDSForest -DomainName $DomainName -DomainNetbiosName $NetbiosName -InstallDns `
            -ForestMode WinThreshold -DomainMode WinThreshold -SafeModeAdministratorPassword $dsrm -Force
    }
}

function Invoke-PostConfigPhase {
    Import-Module ActiveDirectory, DnsServer, DhcpServer

    if ($PSCmdlet.ShouldProcess('DNS', "Forwarder $Forwarder")) {
        Set-DnsServerForwarder -IPAddress $Forwarder -UseRootHint $false
    }
    foreach ($net in '10.0.0.0/16', '10.1.0.0/16', '10.2.0.0/16') {
        $o = $net.Split('/')[0].Split('.')
        $zone = "$($o[1]).$($o[0]).in-addr.arpa"
        if (-not (Get-DnsServerZone -Name $zone -ErrorAction SilentlyContinue) -and $PSCmdlet.ShouldProcess($zone, 'Reverse zone')) {
            Add-DnsServerPrimaryZone -NetworkId $net -ReplicationScope Domain -DynamicUpdate Secure
        }
    }
    foreach ($h in $DeviceRecords.Keys) {
        if (-not (Get-DnsServerResourceRecord -ZoneName $DomainName -Name $h -ErrorAction SilentlyContinue) -and
            $PSCmdlet.ShouldProcess("$h.$DomainName", "A $($DeviceRecords[$h])")) {
            Add-DnsServerResourceRecordA -ZoneName $DomainName -Name $h -IPv4Address $DeviceRecords[$h] -CreatePtr
        }
    }

    # AD sites: rename the default site to HQ, add branch sites, bind subnets.
    $default = Get-ADReplicationSite -Filter "Name -eq 'Default-First-Site-Name'" -ErrorAction SilentlyContinue
    if ($default -and $PSCmdlet.ShouldProcess('Default-First-Site-Name', 'Rename to HQ')) {
        Rename-ADObject -Identity $default.DistinguishedName -NewName 'HQ'
    }
    foreach ($site in $Sites.Keys) {
        if (-not (Get-ADReplicationSite -Filter "Name -eq '$site'" -ErrorAction SilentlyContinue) -and
            $PSCmdlet.ShouldProcess($site, 'Create AD site')) {
            New-ADReplicationSite -Name $site
        }
        foreach ($subnet in $Sites[$site]) {
            if (-not (Get-ADReplicationSubnet -Filter "Name -eq '$subnet'" -ErrorAction SilentlyContinue) -and
                $PSCmdlet.ShouldProcess($subnet, "Bind to site $site")) {
                New-ADReplicationSubnet -Name $subnet -Site $site
            }
        }
    }
    if (-not (Get-ADReplicationSiteLink -Filter "Name -eq 'HQ-BRANCHES'" -ErrorAction SilentlyContinue) -and
        $PSCmdlet.ShouldProcess('HQ-BRANCHES', 'Create site link (cost 100, 15 min)')) {
        New-ADReplicationSiteLink -Name 'HQ-BRANCHES' -SitesIncluded HQ, BR1, BR2 -Cost 100 -ReplicationFrequencyInMinutes 15
    }

    if ($PSCmdlet.ShouldProcess('DHCP', 'Authorise and create HQ scopes')) {
        Add-DhcpServerInDC -DnsName "dc01.$DomainName" -IPAddress 10.0.100.10 -ErrorAction SilentlyContinue
        Add-DhcpServerSecurityGroup -ErrorAction SilentlyContinue
        Set-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\ServerManager\Roles\12' -Name ConfigurationState -Value 2
        Restart-Service DHCPServer
        foreach ($v in 10, 20) {
            $scope = "10.0.$v.0"
            if (-not (Get-DhcpServerv4Scope -ScopeId $scope -ErrorAction SilentlyContinue)) {
                Add-DhcpServerv4Scope -Name "HQ-VLAN$v" -StartRange "10.0.$v.50" -EndRange "10.0.$v.254" `
                    -SubnetMask 255.255.255.0 -LeaseDuration (New-TimeSpan -Hours 8) -State Active
                Set-DhcpServerv4OptionValue -ScopeId $scope -Router "10.0.$v.1" -DnsServer 10.0.100.10 -DnsDomain $DomainName
            }
        }
    }

    if ($PSCmdlet.ShouldProcess('W32Time', 'PDC emulator follows HQ-R1 10.0.0.1')) {
        & w32tm.exe /config /manualpeerlist:'10.0.0.1,0x8' /syncfromflags:manual /reliable:yes /update | Out-Null
        Restart-Service W32Time
    }
    Write-Verbose 'Done. Verify: Get-ADReplicationSubnet -Filter *; Get-DhcpServerv4Scope; nltest /dsgetsite'
}

switch ($Phase) {
    'Promote' { Invoke-PromotePhase }
    'PostConfig' { Invoke-PostConfigPhase }
}
