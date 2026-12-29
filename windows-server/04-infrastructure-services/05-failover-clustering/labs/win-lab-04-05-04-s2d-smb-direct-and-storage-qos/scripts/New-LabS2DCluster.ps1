#Requires -Modules FailoverClusters, Storage
<#
.SYNOPSIS
    Creates the two-node S2D cluster CLU-S2D for win-lab-04-05-04 (run on SRV-S2D01 as a Domain Admin).
.DESCRIPTION
    1. Validates the nodes (S2D, inventory, network, system configuration tests).
    2. Creates CLU-S2D (10.0.100.80) without storage, sets a file share witness.
    3. Names the cluster networks (Mgmt = cluster and client, SMB1/SMB2 = cluster only).
    4. Enables S2D (pool S2D on CLU-S2D) and creates a two-way mirror CSVFS_ReFS volume.
    Wipes nothing by itself: run the documented disk clean-up only on the lab data disks.
    Supports -WhatIf.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string[]] $Node = @('SRV-S2D01', 'SRV-S2D02'),
    [string] $ClusterName = 'CLU-S2D',
    [string] $StaticAddress = '10.0.100.80',
    [string] $Witness = '\\DC01\Witness',
    [string] $VolumeName = 'Vol01',
    [uint64] $VolumeSize = 25GB
)
$ErrorActionPreference = 'Stop'

if ($PSCmdlet.ShouldProcess(($Node -join ','), 'Test-Cluster (S2D)')) {
    Test-Cluster -Node $Node -Include 'Storage Spaces Direct', 'Inventory', 'Network', 'System Configuration' -ReportName "$env:TEMP\s2d-validation" | Out-Null
    Write-Output "Validation report: $env:TEMP\s2d-validation.htm - read every warning before continuing."
}

if (-not (Get-Cluster -Name $ClusterName -ErrorAction SilentlyContinue) -and $PSCmdlet.ShouldProcess($ClusterName, 'New-Cluster -NoStorage')) {
    New-Cluster -Name $ClusterName -Node $Node -StaticAddress $StaticAddress -NoStorage | Out-Null
    Set-ClusterQuorum -Cluster $ClusterName -FileShareWitness $Witness | Out-Null
}

if ($PSCmdlet.ShouldProcess($ClusterName, 'Rename and role cluster networks')) {
    foreach ($net in Get-ClusterNetwork -Cluster $ClusterName) {
        switch -Wildcard ($net.Address) {
            '10.0.100.*' { $net.Name = 'Mgmt'; $net.Role = 'ClusterAndClient' }
            '10.0.130.*' { $net.Name = 'SMB1'; $net.Role = 'Cluster' }
            '10.0.131.*' { $net.Name = 'SMB2'; $net.Role = 'Cluster' }
        }
    }
}

if (-not (Get-StoragePool -FriendlyName 'S2D*' -ErrorAction SilentlyContinue) -and $PSCmdlet.ShouldProcess($ClusterName, 'Enable-ClusterStorageSpacesDirect')) {
    Enable-ClusterStorageSpacesDirect -CimSession $ClusterName -PoolFriendlyName "S2D on $ClusterName" -Confirm:$false | Out-Null
}

if (-not (Get-VirtualDisk -FriendlyName $VolumeName -CimSession $ClusterName -ErrorAction SilentlyContinue) -and
    $PSCmdlet.ShouldProcess($VolumeName, "New two-way mirror CSVFS_ReFS volume ($([math]::Round($VolumeSize / 1GB)) GB)")) {
    New-Volume -CimSession $ClusterName -StoragePoolFriendlyName 'S2D*' -FriendlyName $VolumeName -FileSystem CSVFS_ReFS `
        -ResiliencySettingName Mirror -Size $VolumeSize | Out-Null
}

Get-VirtualDisk -CimSession $ClusterName | Select-Object FriendlyName, ResiliencySettingName, NumberOfDataCopies, HealthStatus, OperationalStatus, Size
