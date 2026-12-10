#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Turns CLU01 into a Hyper-V cluster: CSV, identical switches, live migration network and a highly available VM.

.DESCRIPTION
    Run on SRV-CLN01 after Hyper-V is installed on both nodes (needs the FailoverClusters and Hyper-V modules).
      1. On every node: external switch VM-EXT on adapter 'Converged' (no management OS vNIC), host vNIC 'LM'
         tagged VLAN 120 with the node's LM address.
      2. Adds the available disk with the given name to the cluster and converts it to CSV.
      3. Restricts live migration to the 10.0.120.0/24 cluster network (role 1, excluded networks set on the
         'Virtual Machine' resource type) and renames the cluster networks.
      4. Creates a generation 2 VM on the CSV, attached to VM-EXT VLAN 10, and makes it highly available with
         Add-ClusterVirtualMachineRole; sets preferred owners, priority High and an anti-affinity class name.

.PARAMETER Node
    Cluster nodes. Default SRV-CLN01, SRV-CLN02.

.PARAMETER MigrationIP
    Hashtable node -> LM address. Default SRV-CLN01=10.0.120.71, SRV-CLN02=10.0.120.72.

.PARAMETER CsvDiskName
    Cluster disk resource to convert to CSV. Default 'Cluster Disk 3'.

.PARAMETER VMName
    Highly available VM to create. Default VM-APP01.

.PARAMETER VhdTemplate
    Optional sysprepped VHDX copied as the VM's OS disk; without it an empty 40 GB VHDX is created.

.EXAMPLE
    .\New-LabClusteredVM.ps1 -CsvDiskName 'Cluster Disk 3' -VMName VM-APP01 -WhatIf

.NOTES
    Lab: win-lab-04-05-02-cluster-hyperv-csv. Creating VM-EXT does not move the management IP because the
    management NIC is not used. Static review only - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateCount(2, 4)][string[]]$Node = @('SRV-CLN01', 'SRV-CLN02'),
    [hashtable]$MigrationIP = @{ 'SRV-CLN01' = '10.0.120.71'; 'SRV-CLN02' = '10.0.120.72' },
    [ValidateNotNullOrEmpty()][string]$CsvDiskName = 'Cluster Disk 3',
    [ValidatePattern('^[A-Za-z0-9-]{1,15}$')][string]$VMName = 'VM-APP01',
    [ValidatePattern('\.vhdx$')][string]$VhdTemplate,
    [ValidateRange(1, 4094)][int]$VmVlan = 10
)

$ErrorActionPreference = 'Stop'
Import-Module FailoverClusters

# 1. Identical switch + LM vNIC on every node
foreach ($n in $Node) {
    if ($PSCmdlet.ShouldProcess($n, "Switch VM-EXT on 'Converged', host vNIC LM $($MigrationIP[$n]) VLAN 120")) {
        Invoke-Command -ComputerName $n -ArgumentList $MigrationIP[$n] -ScriptBlock {
            param($ip)
            if (-not (Get-VMSwitch -Name VM-EXT -ErrorAction SilentlyContinue)) {
                New-VMSwitch -Name VM-EXT -NetAdapterName Converged -AllowManagementOS $false | Out-Null
            }
            if (-not (Get-VMNetworkAdapter -ManagementOS -Name LM -ErrorAction SilentlyContinue)) {
                Add-VMNetworkAdapter -ManagementOS -Name LM -SwitchName VM-EXT
                Set-VMNetworkAdapterVlan -ManagementOS -VMNetworkAdapterName LM -Access -VlanId 120
                New-NetIPAddress -InterfaceAlias 'vEthernet (LM)' -IPAddress $ip -PrefixLength 24 | Out-Null
                Set-DnsClient -InterfaceAlias 'vEthernet (LM)' -RegisterThisConnectionsAddress $false
            }
        }
    }
}

# 2. Disk -> CSV
$available = Get-ClusterAvailableDisk -ErrorAction SilentlyContinue
if ($available -and $PSCmdlet.ShouldProcess('available disks', 'Add to cluster')) { $available | Add-ClusterDisk | Out-Null }
$csv = Get-ClusterSharedVolume -Name $CsvDiskName -ErrorAction SilentlyContinue
if (-not $csv -and $PSCmdlet.ShouldProcess($CsvDiskName, 'Convert to Cluster Shared Volume')) {
    $csv = Add-ClusterSharedVolume -Name $CsvDiskName
}
$csvPath = if ($csv) { $csv.SharedVolumeInfo[0].FriendlyVolumeName } else { 'C:\ClusterStorage\Volume1' }

# 3. Networks: name them by subnet, LM = cluster only, exclude every other network from live migration
if ($PSCmdlet.ShouldProcess('cluster networks', 'Rename by subnet, LM role 1, exclude others from live migration')) {
    foreach ($net in Get-ClusterNetwork) {
        switch -Wildcard ($net.Address) {
            '10.0.100.*' { $net.Name = 'Mgmt' }
            '10.0.110.*' { $net.Name = 'iSCSI-A'; $net.Role = 0 }
            '10.0.111.*' { $net.Name = 'iSCSI-B'; $net.Role = 0 }
            '10.0.120.*' { $net.Name = 'LiveMigration'; $net.Role = 1 }
        }
    }
    $exclude = (Get-ClusterNetwork | Where-Object Name -ne 'LiveMigration').Id -join ';'
    Get-ClusterResourceType -Name 'Virtual Machine' | Set-ClusterParameter -Name MigrationExcludeNetworks -Value $exclude
}

# 4. Highly available VM
if (-not (Get-VM -Name $VMName -ErrorAction SilentlyContinue)) {
    $vmPath = Join-Path $csvPath $VMName
    $vhd = Join-Path $vmPath "$VMName.vhdx"
    if ($PSCmdlet.ShouldProcess($VMName, "Create gen 2 VM in $vmPath")) {
        New-Item -Path $vmPath -ItemType Directory -Force | Out-Null
        if ($VhdTemplate) { Copy-Item -Path $VhdTemplate -Destination $vhd } else { New-VHD -Path $vhd -SizeBytes 40GB -Dynamic | Out-Null }
        New-VM -Name $VMName -Generation 2 -MemoryStartupBytes 1GB -VHDPath $vhd -Path $csvPath -SwitchName VM-EXT | Out-Null
        Set-VMNetworkAdapterVlan -VMName $VMName -Access -VlanId $VmVlan
        Set-VM -Name $VMName -CheckpointType Production -AutomaticStopAction ShutDown
    }
}
if (-not (Get-ClusterGroup -Name $VMName -ErrorAction SilentlyContinue)) {
    if ($PSCmdlet.ShouldProcess($VMName, 'Add-ClusterVirtualMachineRole')) {
        Add-ClusterVirtualMachineRole -VMName $VMName | Out-Null
    }
}
if ($PSCmdlet.ShouldProcess($VMName, 'Preferred owners, priority High, anti-affinity class AppTier')) {
    Set-ClusterOwnerNode -Group $VMName -Owners $Node
    $g = Get-ClusterGroup -Name $VMName
    $g.Priority = 3000
    $classes = New-Object System.Collections.Specialized.StringCollection
    $classes.Add('AppTier') | Out-Null
    $g.AntiAffinityClassNames = $classes
}

Get-ClusterSharedVolume | Format-Table Name, State, OwnerNode
Get-ClusterNetwork | Format-Table Name, Address, Role
Get-ClusterGroup -Name $VMName -ErrorAction SilentlyContinue | Format-List Name, OwnerNode, State, Priority, AntiAffinityClassNames
