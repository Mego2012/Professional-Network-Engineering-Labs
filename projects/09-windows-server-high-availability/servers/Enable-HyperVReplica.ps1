<#
.SYNOPSIS
    Builds the SET virtual switch on a Hyper-V host and configures Hyper-V Replica
    from SRV-HV01 (HQ) to SRV-HV02 (BR1) (project 09-windows-server-high-availability).

.DESCRIPTION
    -Phase Switch (run on SRV-HV01):
        Switch Embedded Teaming vSwitch "SETswitch" over NIC "SET1" (HQ-CSW1 Gi2/1) and
        "SET2" (HQ-CSW2 Gi2/1); switch independent, Hyper-V Port load balancing.
        Host vNICs: Management (VLAN 100, 10.0.100.41) and LiveMigration (VLAN 130,
        10.0.130.41). VM traffic uses VLAN 10/100 tags set per VM adapter.
    -Phase ReplicaServer (run on SRV-HV02 and SRV-HV01, so replication can be reversed):
        Enables the Replica server with Kerberos (HTTP 80) and authorises -PrimaryServer
        only, storing replicas in -ReplicaStorage; opens the firewall rule.
    -Phase EnableVm (run on SRV-HV01):
        Enable-VMReplication for -VMName to SRV-HV02, 5-minute frequency, 4 additional
        recovery points, compression, then Start-VMInitialReplication.

    Static review only - not executed on an emulator.

.EXAMPLE
    .\Enable-HyperVReplica.ps1 -Phase Switch -WhatIf

.EXAMPLE
    .\Enable-HyperVReplica.ps1 -Phase EnableVm -VMName APP01
#>
#Requires -Version 5.1
#Requires -RunAsAdministrator
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('Switch', 'ReplicaServer', 'EnableVm')]
    [string]$Phase,

    [ValidateNotNullOrEmpty()][string[]]$TeamMember = @('SET1', 'SET2'),
    [ValidateNotNullOrEmpty()][string]$PrimaryServer = 'srv-hv01.corp.example.com',
    [ValidateNotNullOrEmpty()][string]$ReplicaServer = 'srv-hv02.corp.example.com',
    [ValidateNotNullOrEmpty()][string]$ReplicaStorage = 'D:\Hyper-V\Replica',
    [string[]]$VMName = @('APP01'),
    [ValidateSet(30, 300, 900)][int]$FrequencySec = 300
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module Hyper-V

switch ($Phase) {
    'Switch' {
        if (-not (Get-VMSwitch -Name 'SETswitch' -ErrorAction SilentlyContinue) -and
            $PSCmdlet.ShouldProcess(($TeamMember -join ', '), 'Create SET vSwitch SETswitch')) {
            New-VMSwitch -Name 'SETswitch' -NetAdapterName $TeamMember -EnableEmbeddedTeaming $true -AllowManagementOS $false | Out-Null
            Set-VMSwitchTeam -Name 'SETswitch' -LoadBalancingAlgorithm HyperVPort
        }
        $vnics = @(
            @{ Name = 'Management'; Vlan = 100; Ip = '10.0.100.41'; Gw = '10.0.100.1' },
            @{ Name = 'LiveMigration'; Vlan = 130; Ip = '10.0.130.41'; Gw = $null }
        )
        foreach ($v in $vnics) {
            if (-not (Get-VMNetworkAdapter -ManagementOS -Name $v.Name -ErrorAction SilentlyContinue) -and
                $PSCmdlet.ShouldProcess($v.Name, "Add host vNIC VLAN $($v.Vlan) $($v.Ip)")) {
                Add-VMNetworkAdapter -ManagementOS -SwitchName 'SETswitch' -Name $v.Name
                Set-VMNetworkAdapterVlan -ManagementOS -VMNetworkAdapterName $v.Name -Access -VlanId $v.Vlan
                $alias = "vEthernet ($($v.Name))"
                if ($v.Gw) {
                    New-NetIPAddress -InterfaceAlias $alias -IPAddress $v.Ip -PrefixLength 24 -DefaultGateway $v.Gw | Out-Null
                    Set-DnsClientServerAddress -InterfaceAlias $alias -ServerAddresses '10.0.100.11', '10.0.100.12'
                }
                else {
                    New-NetIPAddress -InterfaceAlias $alias -IPAddress $v.Ip -PrefixLength 24 | Out-Null
                    Set-DnsClient -InterfaceAlias $alias -RegisterThisConnectionsAddress $false
                }
            }
        }
        if ($PSCmdlet.ShouldProcess('Live migration', 'Kerberos, SMB, only on 10.0.130.0/24')) {
            Enable-VMMigration
            Set-VMHost -VirtualMachineMigrationAuthenticationType Kerberos -VirtualMachineMigrationPerformanceOption SMB
            Get-VMMigrationNetwork | Remove-VMMigrationNetwork -ErrorAction SilentlyContinue
            Add-VMMigrationNetwork -Subnet '10.0.130.0/24'
        }
    }
    'ReplicaServer' {
        if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, "Enable Replica server (Kerberos/HTTP) for $PrimaryServer")) {
            New-Item -Path $ReplicaStorage -ItemType Directory -Force | Out-Null
            Set-VMReplicationServer -ReplicationEnabled $true -AllowedAuthenticationType Kerberos `
                -KerberosAuthenticationPort 80 -ReplicationAllowedFromAnyServer $false
            if (-not (Get-VMReplicationAuthorizationEntry -ErrorAction SilentlyContinue | Where-Object { $_.AllowedPrimaryServer -eq $PrimaryServer })) {
                New-VMReplicationAuthorizationEntry -AllowedPrimaryServer $PrimaryServer -ReplicaStorageLocation $ReplicaStorage -TrustGroup 'CORP-HQ' | Out-Null
            }
            Enable-NetFirewallRule -DisplayName 'Hyper-V Replica HTTP Listener (TCP-In)'
        }
    }
    'EnableVm' {
        foreach ($vm in $VMName) {
            if (-not (Get-VMReplication -VMName $vm -ErrorAction SilentlyContinue) -and
                $PSCmdlet.ShouldProcess($vm, "Enable replication to $ReplicaServer every $FrequencySec s")) {
                Enable-VMReplication -VMName $vm -ReplicaServerName $ReplicaServer -ReplicaServerPort 80 `
                    -AuthenticationType Kerberos -ReplicationFrequencySec $FrequencySec -RecoveryHistory 4 `
                    -CompressionEnabled $true
                Start-VMInitialReplication -VMName $vm
            }
        }
        Get-VMReplication | Format-Table VMName, State, Health, Mode, FrequencySec, PrimaryServer, ReplicaServer -AutoSize |
            Out-String | Write-Output
    }
}
