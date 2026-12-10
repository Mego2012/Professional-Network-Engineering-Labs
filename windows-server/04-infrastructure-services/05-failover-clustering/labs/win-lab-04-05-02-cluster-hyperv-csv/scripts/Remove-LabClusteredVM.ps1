#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Removes the highly available VM, Storage QoS policies, CSV and Hyper-V networking added by lab 04-05-02.

.DESCRIPTION
    - Removes the clustered VM role (Remove-ClusterGroup -RemoveResources), deletes the VM on its owner node
      and its folder on the CSV.
    - Removes the Gold and Bronze Storage QoS policies.
    - With -RemoveCsv: converts the CSV back to a normal cluster disk and removes it from the cluster.
    - With -RemoveSwitch: removes host vNIC LM and switch VM-EXT on every node and resets the
      MigrationExcludeNetworks parameter.

.PARAMETER VMName
    Default VM-APP01.

.PARAMETER CsvDiskName
    Default 'Cluster Disk 3'.

.EXAMPLE
    .\Remove-LabClusteredVM.ps1 -RemoveCsv -RemoveSwitch -WhatIf

.NOTES
    Lab: win-lab-04-05-02-cluster-hyperv-csv. Static review only - not executed.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [ValidatePattern('^[A-Za-z0-9-]{1,15}$')][string]$VMName = 'VM-APP01',
    [string]$CsvDiskName = 'Cluster Disk 3',
    [string[]]$Node = @('SRV-CLN01', 'SRV-CLN02'),
    [switch]$RemoveCsv,
    [switch]$RemoveSwitch
)

$ErrorActionPreference = 'Stop'
Import-Module FailoverClusters

$group = Get-ClusterGroup -Name $VMName -ErrorAction SilentlyContinue
if ($group) {
    $owner = $group.OwnerNode.Name
    if ($PSCmdlet.ShouldProcess($VMName, "Stop, remove cluster role and delete VM on $owner")) {
        Stop-ClusterGroup -Name $VMName | Out-Null
        $vm = Get-VM -ComputerName $owner -Name $VMName
        $folder = $vm.Path
        Remove-ClusterGroup -Name $VMName -RemoveResources -Force
        Remove-VM -ComputerName $owner -Name $VMName -Force
        Invoke-Command -ComputerName $owner -ArgumentList $folder -ScriptBlock { param($f) Remove-Item -Path $f -Recurse -Force }
    }
}
foreach ($p in 'Gold', 'Bronze') {
    if ((Get-StorageQosPolicy -Name $p -ErrorAction SilentlyContinue) -and $PSCmdlet.ShouldProcess($p, 'Remove Storage QoS policy')) {
        Remove-StorageQosPolicy -Name $p -Confirm:$false
    }
}
if ($RemoveCsv -and (Get-ClusterSharedVolume -Name $CsvDiskName -ErrorAction SilentlyContinue) -and
    $PSCmdlet.ShouldProcess($CsvDiskName, 'Remove from CSV and from the cluster')) {
    Remove-ClusterSharedVolume -Name $CsvDiskName
    Remove-ClusterResource -Name $CsvDiskName -Force
}
if ($RemoveSwitch) {
    if ($PSCmdlet.ShouldProcess('Virtual Machine resource type', 'Clear MigrationExcludeNetworks')) {
        Get-ClusterResourceType -Name 'Virtual Machine' | Set-ClusterParameter -Name MigrationExcludeNetworks -Value ''
    }
    foreach ($n in $Node) {
        if ($PSCmdlet.ShouldProcess($n, 'Remove host vNIC LM and switch VM-EXT')) {
            Invoke-Command -ComputerName $n -ScriptBlock {
                Remove-VMNetworkAdapter -ManagementOS -Name LM -ErrorAction SilentlyContinue
                Remove-VMSwitch -Name VM-EXT -Force -ErrorAction SilentlyContinue
            }
        }
    }
}
