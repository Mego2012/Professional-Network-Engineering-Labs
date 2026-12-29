#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Builds Pool1 with a tiered mirror space (P:) and a thin parity space (A:) on SRV-FS02 - win-lab-04-01-04.
.DESCRIPTION
    Uses five poolable disks: the two smallest-numbered are tagged SSD, the other three HDD (virtual disks report
    'Unspecified', so the lab sets media types explicitly). One more disk stays out of the pool for the growth task.
      Projects : fixed, tiered - SSD mirror tier 6 GB + HDD mirror tier 10 GB, NTFS, P:
      Archive  : thin parity over the HDDs, 40 GB logical (over-provisioned on purpose), NTFS 64 KB, A:
    Supports -WhatIf.
#>
[CmdletBinding(SupportsShouldProcess)]
param([int] $PoolDiskCount = 5)
$ErrorActionPreference = 'Stop'

$disks = Get-PhysicalDisk -CanPool $true | Sort-Object DeviceId | Select-Object -First $PoolDiskCount
if ($disks.Count -lt $PoolDiskCount) { throw "Need $PoolDiskCount poolable disks, found $($disks.Count)." }

if (-not (Get-StoragePool -FriendlyName Pool1 -ErrorAction SilentlyContinue) -and $PSCmdlet.ShouldProcess('Pool1', "Create pool from $PoolDiskCount disks")) {
    $sub = Get-StorageSubSystem -FriendlyName 'Windows Storage*'
    New-StoragePool -FriendlyName Pool1 -StorageSubSystemUniqueId $sub.UniqueId -PhysicalDisks $disks | Out-Null
    $pd = Get-StoragePool Pool1 | Get-PhysicalDisk | Sort-Object DeviceId
    $pd[0..1] | Set-PhysicalDisk -MediaType SSD
    $pd[2..4] | Set-PhysicalDisk -MediaType HDD
}

if (-not (Get-VirtualDisk -FriendlyName Projects -ErrorAction SilentlyContinue) -and $PSCmdlet.ShouldProcess('Projects', 'Tiered fixed mirror space')) {
    $ssd = New-StorageTier -StoragePoolFriendlyName Pool1 -FriendlyName SSDTier -MediaType SSD -ResiliencySettingName Mirror
    $hdd = New-StorageTier -StoragePoolFriendlyName Pool1 -FriendlyName HDDTier -MediaType HDD -ResiliencySettingName Mirror
    New-VirtualDisk -StoragePoolFriendlyName Pool1 -FriendlyName Projects -StorageTiers $ssd, $hdd -StorageTierSizes 6GB, 10GB |
        Get-Disk | Initialize-Disk -PartitionStyle GPT -PassThru |
        New-Partition -UseMaximumSize -DriveLetter P | Format-Volume -FileSystem NTFS -NewFileSystemLabel Projects | Out-Null
}

if (-not (Get-VirtualDisk -FriendlyName Archive -ErrorAction SilentlyContinue) -and $PSCmdlet.ShouldProcess('Archive', 'Thin parity space 40 GB')) {
    $hddDisks = Get-StoragePool Pool1 | Get-PhysicalDisk | Where-Object MediaType -eq HDD
    New-VirtualDisk -StoragePoolFriendlyName Pool1 -FriendlyName Archive -ResiliencySettingName Parity -ProvisioningType Thin `
        -Size 40GB -PhysicalDisksToUse $hddDisks |
        Get-Disk | Initialize-Disk -PartitionStyle GPT -PassThru |
        New-Partition -UseMaximumSize -DriveLetter A | Format-Volume -FileSystem NTFS -AllocationUnitSize 65536 -NewFileSystemLabel Archive | Out-Null
}

Get-VirtualDisk | Select-Object FriendlyName, ResiliencySettingName, ProvisioningType, Size, FootprintOnPool, HealthStatus
Get-StoragePool Pool1 | Select-Object FriendlyName, @{ n = 'SizeGB'; e = { [math]::Round($_.Size / 1GB) } }, @{ n = 'AllocatedGB'; e = { [math]::Round($_.AllocatedSize / 1GB) } }
