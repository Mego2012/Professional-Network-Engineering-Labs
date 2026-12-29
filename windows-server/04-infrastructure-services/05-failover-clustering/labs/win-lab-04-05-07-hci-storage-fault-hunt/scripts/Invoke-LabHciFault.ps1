#Requires -RunAsAdministrator
<#
.SYNOPSIS
    ANSWER KEY - injects the six faults of win-lab-04-05-07. Learners must not read this file first.
.DESCRIPTION
    Run on SRV-S2D01 (F1-F4) and on SRV-SR01 (F5-F6) as a Domain Admin.
      F1 Scale unit SRV-S2D02 left in storage maintenance mode
      F2 Pool reserve capacity consumed by a fixed-provisioned 'Scratch' mirror volume
      F3 SMB1 and SMB2 cluster networks set to role None (east-west traffic falls back to Mgmt)
      F4 Aggregated QoS policy 'Shared' (max 200 IOPS) on every VHDX + minimum 2000 IOPS on VM-APP01
      F5 Storage Replica network constraint moved to a disabled interface on SRV-SR02
      F6 AllowVolumeResize enabled and only the source data volume grown by 1 GB
    Supports -WhatIf.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)] [ValidateSet('F1', 'F2', 'F3', 'F4', 'F5', 'F6')] [string[]] $Fault,
    [string] $Cluster = 'CLU-S2D'
)
$ErrorActionPreference = 'Stop'

foreach ($f in $Fault) {
    switch ($f) {
        'F1' {
            if ($PSCmdlet.ShouldProcess('SRV-S2D02', 'Enable-StorageMaintenanceMode (without drain)')) {
                Get-StorageScaleUnit -FriendlyName SRV-S2D02 -CimSession $Cluster | Enable-StorageMaintenanceMode
            }
        }
        'F2' {
            $free = (Get-StoragePool -FriendlyName 'S2D*' -CimSession $Cluster | ForEach-Object { $_.Size - $_.AllocatedSize })
            $size = [uint64]([math]::Floor(($free * 0.45) / 1GB) * 1GB)    # mirror footprint ~2x -> ~90 % of free space
            if ($PSCmdlet.ShouldProcess('Scratch', "New fixed mirror volume $([math]::Round($size / 1GB)) GB")) {
                New-Volume -CimSession $Cluster -StoragePoolFriendlyName 'S2D*' -FriendlyName Scratch -FileSystem CSVFS_ReFS `
                    -ResiliencySettingName Mirror -ProvisioningType Fixed -Size $size | Out-Null
            }
        }
        'F3' {
            if ($PSCmdlet.ShouldProcess($Cluster, 'Cluster networks SMB1/SMB2 role None')) {
                Get-ClusterNetwork -Cluster $Cluster | Where-Object Name -in 'SMB1', 'SMB2' | ForEach-Object { $_.Role = 'None' }
            }
        }
        'F4' {
            if ($PSCmdlet.ShouldProcess($Cluster, 'Aggregated policy Shared on all VHDX; minimum 2000 on VM-APP01')) {
                $shared = New-StorageQosPolicy -CimSession $Cluster -Name Shared -PolicyType Aggregated -MaximumIops 200
                $gold = New-StorageQosPolicy -CimSession $Cluster -Name GoldMin -PolicyType Dedicated -MinimumIops 2000
                foreach ($n in 'SRV-S2D01', 'SRV-S2D02') {
                    Get-VM -ComputerName $n | Get-VMHardDiskDrive | ForEach-Object {
                        $id = if ($_.VMName -eq 'VM-APP01') { $gold.PolicyId } else { $shared.PolicyId }
                        Set-VMHardDiskDrive -VMHardDiskDrive $_ -QoSPolicyID $id
                    }
                }
            }
        }
        'F5' {
            $dead = Get-NetAdapter -CimSession SRV-SR02 -Name REP
            if ($PSCmdlet.ShouldProcess('SRV-SR02 REP', 'Disable adapter (constraint keeps pointing to it)')) {
                Disable-NetAdapter -CimSession SRV-SR02 -Name $dead.Name -Confirm:$false
            }
        }
        'F6' {
            if ($PSCmdlet.ShouldProcess('RG01 D:', 'AllowVolumeResize and grow source by 1 GB')) {
                Set-SRGroup -ComputerName SRV-SR01 -Name RG01 -AllowVolumeResize $true
                $p = Get-Partition -CimSession SRV-SR01 -DriveLetter D
                Resize-Partition -CimSession SRV-SR01 -DriveLetter D -Size ($p.Size + 1GB)
            }
        }
    }
    Write-Output "Injected $f"
}
