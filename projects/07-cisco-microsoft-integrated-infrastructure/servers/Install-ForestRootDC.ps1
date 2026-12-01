<#
.SYNOPSIS
    Builds DC01 (forest root DC, DNS, PDC emulator time source) for project
    07-cisco-microsoft-integrated-infrastructure.

.DESCRIPTION
    Two phases on a fresh Windows Server 2022 host connected to HQ-CSW1 Gi1/0 (VLAN 100):

      -Phase Promote     Static IP 10.0.100.11/24, rename, install AD DS + DNS and
                         create the forest corp.example.com (NetBIOS CORP). The DSRM
                         password is read with Read-Host -AsSecureString. Reboots.

      -Phase PostConfig  DNS forwarder, reverse lookup zones for every VLAN,
                         scavenging, the OU structure and the security groups the
                         Cisco/NPS integration depends on (GG-Network-Admins,
                         GG-Network-Helpdesk, GG-Wired-Users, GG-Wired-Computers),
                         and configures the PDC emulator to take time from HQ-R1
                         (10.0.0.1) so AD Kerberos time and Cisco log timestamps share
                         one NTP hierarchy.

    Static review only - not executed on an emulator.

.PARAMETER Phase
    Promote or PostConfig.

.PARAMETER NtpSource
    NTP server(s) for the PDC emulator, space separated, with the 0x8 (client) flag.

.EXAMPLE
    .\Install-ForestRootDC.ps1 -Phase Promote -WhatIf

.EXAMPLE
    .\Install-ForestRootDC.ps1 -Phase PostConfig -Verbose
#>
#Requires -Version 5.1
#Requires -RunAsAdministrator
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('Promote', 'PostConfig')]
    [string]$Phase,

    [ValidateNotNullOrEmpty()][string]$InterfaceAlias = 'Ethernet',
    [ValidatePattern('^[A-Za-z0-9-]{1,15}$')][string]$NewComputerName = 'DC01',
    [ValidatePattern('^\d{1,3}(\.\d{1,3}){3}$')][string]$IPAddress = '10.0.100.11',
    [ValidateRange(8, 30)][int]$PrefixLength = 24,
    [ValidatePattern('^\d{1,3}(\.\d{1,3}){3}$')][string]$DefaultGateway = '10.0.100.1',
    [ValidateNotNullOrEmpty()][string]$DomainName = 'corp.example.com',
    [ValidateNotNullOrEmpty()][string]$NetbiosName = 'CORP',
    [ValidateNotNullOrEmpty()][string[]]$Forwarder = @('203.0.113.1'),
    [ValidateNotNullOrEmpty()][string]$NtpSource = '10.0.0.1,0x8'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Set-StaticAddress {
    [CmdletBinding(SupportsShouldProcess = $true)]
    param([string]$Alias, [string]$Address, [int]$Prefix, [string]$Gateway, [string[]]$Dns)
    $nic = Get-NetAdapter -Name $Alias
    $present = Get-NetIPAddress -InterfaceIndex $nic.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue |
        Where-Object { $_.IPAddress -eq $Address }
    if (-not $present -and $PSCmdlet.ShouldProcess($Alias, "Set $Address/$Prefix gw $Gateway")) {
        Set-NetIPInterface -InterfaceIndex $nic.ifIndex -Dhcp Disabled
        Get-NetIPAddress -InterfaceIndex $nic.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue |
            Remove-NetIPAddress -Confirm:$false
        New-NetIPAddress -InterfaceIndex $nic.ifIndex -IPAddress $Address -PrefixLength $Prefix -DefaultGateway $Gateway | Out-Null
    }
    if ($PSCmdlet.ShouldProcess($Alias, "Set DNS client to $($Dns -join ', ')")) {
        Set-DnsClientServerAddress -InterfaceIndex $nic.ifIndex -ServerAddresses $Dns
    }
}

if ($Phase -eq 'Promote') {
    # The forest root points to itself first, then to its partner DC once DC02 exists.
    Set-StaticAddress -Alias $InterfaceAlias -Address $IPAddress -Prefix $PrefixLength -Gateway $DefaultGateway -Dns @('127.0.0.1')

    if ($env:COMPUTERNAME -ne $NewComputerName -and $PSCmdlet.ShouldProcess($env:COMPUTERNAME, "Rename to $NewComputerName")) {
        Rename-Computer -NewName $NewComputerName -Force
        Write-Warning "Renamed to $NewComputerName. Reboot, then run -Phase Promote again."
        return
    }

    if ($PSCmdlet.ShouldProcess('AD-Domain-Services, DNS', 'Install Windows features')) {
        Install-WindowsFeature -Name AD-Domain-Services, DNS -IncludeManagementTools | Out-Null
    }

    $dsrm = Read-Host -Prompt 'Directory Services Restore Mode password' -AsSecureString
    if ($PSCmdlet.ShouldProcess($DomainName, 'Create new AD DS forest')) {
        Import-Module ADDSDeployment
        Install-ADDSForest -DomainName $DomainName -DomainNetbiosName $NetbiosName `
            -ForestMode 'WinThreshold' -DomainMode 'WinThreshold' -InstallDns `
            -DatabasePath 'C:\Windows\NTDS' -LogPath 'C:\Windows\NTDS' -SysvolPath 'C:\Windows\SYSVOL' `
            -SafeModeAdministratorPassword $dsrm -NoRebootOnCompletion:$false -Force
    }
    return
}

# ----------------------------- PostConfig ---------------------------------
Import-Module ActiveDirectory
Import-Module DnsServer
$domainDn = (Get-ADDomain).DistinguishedName

# DNS: forwarder, reverse zones (AD-integrated, forest-wide), scavenging
if ($PSCmdlet.ShouldProcess('DNS', "Set forwarders $($Forwarder -join ', ')")) {
    Set-DnsServerForwarder -IPAddress $Forwarder -UseRootHint $false
}
$reverseNetworks = '10.0.10.0/24', '10.0.20.0/24', '10.0.30.0/24', '10.0.40.0/24', '10.0.99.0/24', '10.0.100.0/24'
$existingZones = (Get-DnsServerZone).ZoneName
foreach ($net in $reverseNetworks) {
    $octets = ($net -split '/')[0] -split '\.'
    $zoneName = '{0}.{1}.{2}.in-addr.arpa' -f $octets[2], $octets[1], $octets[0]
    if ($existingZones -notcontains $zoneName -and $PSCmdlet.ShouldProcess($zoneName, 'Create reverse zone')) {
        Add-DnsServerPrimaryZone -NetworkId $net -ReplicationScope Forest -DynamicUpdate Secure
    }
}
if ($PSCmdlet.ShouldProcess('DNS', 'Enable scavenging (7 day no-refresh/refresh)')) {
    Set-DnsServerScavenging -ScavengingState $true -ScavengingInterval 7.00:00:00 `
        -RefreshInterval 7.00:00:00 -NoRefreshInterval 7.00:00:00 -ApplyOnAllZones
}
# Static A records for the network devices so syslog/NPS logs resolve to names
$records = @{ 'HQ-R1' = '10.0.0.1'; 'HQ-CSW1' = '10.0.99.1'; 'HQ-ASW1' = '10.0.99.11'; 'HQ-ASW2' = '10.0.99.12'; 'SYSLOG01' = '10.0.100.20' }
foreach ($name in $records.Keys) {
    if (-not (Get-DnsServerResourceRecord -ZoneName $DomainName -Name $name -ErrorAction SilentlyContinue) -and
        $PSCmdlet.ShouldProcess("$name.$DomainName", "Add A record $($records[$name])")) {
        Add-DnsServerResourceRecordA -ZoneName $DomainName -Name $name -IPv4Address $records[$name] -CreatePtr
    }
}

# OU structure
$ous = 'CORP', 'Users,OU=CORP', 'Workstations,OU=CORP', 'Servers,OU=CORP', 'Groups,OU=CORP', 'Service Accounts,OU=CORP'
foreach ($ou in $ous) {
    $parts = $ou -split ',', 2
    $name = $parts[0]
    $path = if ($parts.Count -gt 1) { "$($parts[1]),$domainDn" } else { $domainDn }
    if (-not (Get-ADOrganizationalUnit -Filter "Name -eq '$name'" -SearchBase $path -SearchScope OneLevel -ErrorAction SilentlyContinue) -and
        $PSCmdlet.ShouldProcess("OU=$name,$path", 'Create OU')) {
        New-ADOrganizationalUnit -Name $name -Path $path -ProtectedFromAccidentalDeletion $true
    }
}

# Groups referenced by NPS network policies (README section 7)
$groupPath = "OU=Groups,OU=CORP,$domainDn"
$groups = @{
    'GG-Network-Admins'   = 'Full (priv 15) SSH access to Cisco devices via NPS'
    'GG-Network-Helpdesk' = 'Read-only (priv 1) SSH access to Cisco devices via NPS'
    'GG-Wired-Users'      = 'Users allowed on wired 802.1X ports (VLAN 10)'
    'GG-Wired-Computers'  = 'Domain computers allowed on wired 802.1X ports (VLAN 10)'
    'GG-Printers-MAB'     = 'Printer MAC-address accounts authorised by MAB (VLAN 40)'
}
foreach ($g in $groups.Keys) {
    if (-not (Get-ADGroup -Filter "Name -eq '$g'" -ErrorAction SilentlyContinue) -and
        $PSCmdlet.ShouldProcess($g, 'Create global security group')) {
        New-ADGroup -Name $g -GroupScope Global -GroupCategory Security -Path $groupPath -Description $groups[$g]
    }
}
if ($PSCmdlet.ShouldProcess('GG-Wired-Computers', 'Add Domain Computers as member')) {
    Add-ADGroupMember -Identity 'GG-Wired-Computers' -Members 'Domain Computers'
}

# Time: PDC emulator syncs to HQ-R1; every other domain member uses NT5DS
if ($PSCmdlet.ShouldProcess('W32Time', "Use $NtpSource as reliable external source")) {
    & w32tm.exe /config /manualpeerlist:$NtpSource /syncfromflags:manual /reliable:yes /update | Out-Null
    Restart-Service -Name W32Time
    & w32tm.exe /resync /rediscover | Out-Null
}

Write-Output 'DC01 post-configuration complete. Verify with: dcdiag /q ; w32tm /query /status ; Get-DnsServerZone'
