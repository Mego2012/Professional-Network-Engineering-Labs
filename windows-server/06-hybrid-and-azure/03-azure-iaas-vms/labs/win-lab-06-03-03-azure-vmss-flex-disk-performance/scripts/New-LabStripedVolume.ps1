<#
.SYNOPSIS
    In-guest script for vm-db01: pools every poolable data disk into one Simple (striped) Storage Spaces volume.

.DESCRIPTION
    Sent with Invoke-AzVMRunCommand. Creates pool 'pool-data', a fixed Simple virtual disk with one column per disk and
    64 KB interleave, and an NTFS volume S: with 64 KB allocation units (a common layout for database files).
    Azure already keeps three copies of each managed disk, so Simple resiliency is normal here; the stripe adds
    IOPS/throughput up to the VM size limit.

.NOTES
    Lab: win-lab-06-03-03-azure-vmss-flex-disk-performance. Static review only - not executed.
#>
$ErrorActionPreference = 'Stop'
$disks = Get-PhysicalDisk -CanPool $true
if ($disks.Count -lt 2) {
    "Only $($disks.Count) poolable disk(s). Initialized disks are not poolable: check Get-PhysicalDisk | ft FriendlyName, CanPool, CannotPoolReason"
    return
}
$sub = Get-StorageSubSystem -FriendlyName 'Windows Storage*'
New-StoragePool -FriendlyName pool-data -StorageSubSystemUniqueId $sub.UniqueId -PhysicalDisks $disks | Out-Null
New-VirtualDisk -StoragePoolFriendlyName pool-data -FriendlyName vd-data -ResiliencySettingName Simple `
    -NumberOfColumns $disks.Count -Interleave 65536 -ProvisioningType Fixed -UseMaximumSize | Out-Null
$vd = Get-VirtualDisk -FriendlyName vd-data | Get-Disk
Initialize-Disk -Number $vd.Number -PartitionStyle GPT
New-Partition -DiskNumber $vd.Number -UseMaximumSize -DriveLetter S |
    Format-Volume -FileSystem NTFS -AllocationUnitSize 65536 -NewFileSystemLabel 'SQLData' -Confirm:$false | Out-Null
Get-VirtualDisk -FriendlyName vd-data | Format-List FriendlyName, ResiliencySettingName, NumberOfColumns, Interleave, Size | Out-String
