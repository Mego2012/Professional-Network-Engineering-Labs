#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Configures a nested Hyper-V host (HV01/HV02): role, switch, tagged vNICs, live migration, replica.

.DESCRIPTION
    Run inside each nested host. First run installs Hyper-V and restarts (unless -NoRestart).
    Second run:
      - creates external switch VM-EXT on the guest NIC with a management vNIC tagged VLAN 100
      - adds host vNIC 'LM' tagged VLAN 120 for live migration
      - assigns the management and migration addresses
      - enables live migration (Kerberos, compression, only on the migration subnet)
      - configures Kerberos constrained delegation from this host to the partner for
        'cifs' and 'Microsoft Virtual System Migration Service'
      - enables this host as a Hyper-V Replica server (Kerberos/HTTP) and opens its firewall rule

.PARAMETER ManagementIP
    Management address (VLAN 100).

.PARAMETER MigrationIP
    Live migration address (VLAN 120).

.PARAMETER PartnerHost
    NetBIOS name of the other Hyper-V host.

.PARAMETER PhysicalAdapter
    Guest NIC to bind the external switch to. Default Ethernet.

.PARAMETER ReplicaPath
    Default storage location for incoming replicas.

.PARAMETER NoRestart
    Do not restart automatically after installing Hyper-V.

.EXAMPLE
    .\Set-LabHyperVHostNetwork.ps1 -ManagementIP 10.0.100.61 -MigrationIP 10.0.120.61 -PartnerHost HV02 -WhatIf

.NOTES
    Lab: win-lab-04-04-hyperv-vswitch-replica. Creating the switch moves the IP to the vNIC - use the VM console.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][ipaddress]$ManagementIP,
    [Parameter(Mandatory)][ipaddress]$MigrationIP,
    [Parameter(Mandatory)][ValidatePattern('^[A-Za-z0-9-]{1,15}$')][string]$PartnerHost,
    [ValidateNotNullOrEmpty()][string]$PhysicalAdapter = 'Ethernet',
    [ValidatePattern('^[A-Za-z]:\\')][string]$ReplicaPath = 'D:\Replica',
    [switch]$NoRestart
)

$ErrorActionPreference = 'Stop'

if (-not (Get-WindowsFeature -Name Hyper-V).Installed) {
    if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Install Hyper-V and management tools')) {
        Install-WindowsFeature -Name Hyper-V, RSAT-AD-PowerShell -IncludeManagementTools -Restart:(-not $NoRestart) | Out-Null
        Write-Warning 'Hyper-V installed. Run this script again after the restart.'
        return
    }
}
Import-Module Hyper-V

# Switch and host vNICs
if (-not (Get-VMSwitch -Name 'VM-EXT' -ErrorAction SilentlyContinue)) {
    if ($PSCmdlet.ShouldProcess('VM-EXT', "Create external switch on $PhysicalAdapter")) {
        New-VMSwitch -Name 'VM-EXT' -NetAdapterName $PhysicalAdapter -AllowManagementOS $true | Out-Null
    }
}
if (-not (Get-VMNetworkAdapter -ManagementOS -Name 'LM' -ErrorAction SilentlyContinue)) {
    if ($PSCmdlet.ShouldProcess('LM', 'Add live migration host vNIC')) {
        Add-VMNetworkAdapter -ManagementOS -Name 'LM' -SwitchName 'VM-EXT'
    }
}
if ($PSCmdlet.ShouldProcess('Host vNICs', 'Tag VM-EXT=100, LM=120 and set addresses')) {
    Set-VMNetworkAdapterVlan -ManagementOS -VMNetworkAdapterName 'VM-EXT' -Access -VlanId 100
    Set-VMNetworkAdapterVlan -ManagementOS -VMNetworkAdapterName 'LM' -Access -VlanId 120
    $plan = @(
        @{ Alias = 'vEthernet (VM-EXT)'; IP = $ManagementIP.IPAddressToString; Gw = '10.0.100.1' },
        @{ Alias = 'vEthernet (LM)'; IP = $MigrationIP.IPAddressToString; Gw = $null }
    )
    foreach ($p in $plan) {
        if (-not (Get-NetIPAddress -InterfaceAlias $p.Alias -IPAddress $p.IP -ErrorAction SilentlyContinue)) {
            Get-NetIPAddress -InterfaceAlias $p.Alias -AddressFamily IPv4 -ErrorAction SilentlyContinue |
                Remove-NetIPAddress -Confirm:$false
            $ipArgs = @{ InterfaceAlias = $p.Alias; IPAddress = $p.IP; PrefixLength = 24 }
            if ($p.Gw) { $ipArgs.DefaultGateway = $p.Gw }
            New-NetIPAddress @ipArgs | Out-Null
        }
    }
    Set-DnsClientServerAddress -InterfaceAlias 'vEthernet (VM-EXT)' -ServerAddresses 10.0.100.10
    Set-DnsClient -InterfaceAlias 'vEthernet (LM)' -RegisterThisConnectionsAddress $false
}

# Live migration
$lmSubnet = ($MigrationIP.IPAddressToString -replace '\.\d+$', '.0') + '/24'
if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, "Enable Kerberos live migration on $lmSubnet")) {
    Enable-VMMigration
    Set-VMHost -VirtualMachineMigrationAuthenticationType Kerberos -VirtualMachineMigrationPerformanceOption Compression `
        -UseAnyNetworkForMigration $false -MaximumVirtualMachineMigrations 2 -MaximumStorageMigrations 2
    if (-not (Get-VMMigrationNetwork | Where-Object Subnet -eq $lmSubnet)) { Add-VMMigrationNetwork -Subnet $lmSubnet }
}

# Constrained delegation (this host may delegate to the partner)
if ($PSCmdlet.ShouldProcess("$env:COMPUTERNAME -> $PartnerHost", 'Configure Kerberos constrained delegation')) {
    Import-Module ActiveDirectory
    $partnerFqdn = (Get-ADComputer -Identity $PartnerHost -Properties DNSHostName).DNSHostName
    $spns = foreach ($svc in 'cifs', 'Microsoft Virtual System Migration Service') { "$svc/$PartnerHost"; "$svc/$partnerFqdn" }
    $current = (Get-ADComputer -Identity $env:COMPUTERNAME -Properties 'msDS-AllowedToDelegateTo').'msDS-AllowedToDelegateTo'
    $missing = $spns | Where-Object { $_ -notin $current }
    if ($missing) { Set-ADComputer -Identity $env:COMPUTERNAME -Add @{ 'msDS-AllowedToDelegateTo' = [string[]]$missing } }
}

# Replica server
if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, "Enable Hyper-V Replica server (Kerberos/HTTP, $ReplicaPath)")) {
    New-Item -Path $ReplicaPath -ItemType Directory -Force | Out-Null
    Set-VMReplicationServer -ReplicationEnabled $true -AllowedAuthenticationType Kerberos `
        -KerberosAuthenticationPort 80 -ReplicationAllowedFromAnyServer $true -DefaultStorageLocation $ReplicaPath
    Enable-NetFirewallRule -DisplayName 'Hyper-V Replica HTTP Listener (TCP-In)'
}

Get-VMNetworkAdapterVlan -ManagementOS | Format-Table ParentAdapter, OperationMode, AccessVlanId -AutoSize
Get-VMHost | Format-List VirtualMachineMigrationEnabled, VirtualMachineMigrationAuthenticationType, UseAnyNetworkForMigration
