<#
.SYNOPSIS
    In-guest script: rescans disks and extends every partition that has unallocated space behind it.

.DESCRIPTION
    Run with Invoke-AzVMRunCommand after enlarging a managed disk in Azure (data disk online, OS disk after
    deallocation). Only basic disks with a simple layout are handled; striped Storage Spaces volumes are not.

.NOTES
    Lab: win-lab-06-03-01-azure-vm-disks-network-basics. Static review only - not executed.
#>
$ErrorActionPreference = 'Stop'
Update-HostStorageCache
foreach ($part in Get-Partition | Where-Object DriveLetter) {
    $max = (Get-PartitionSupportedSize -DiskNumber $part.DiskNumber -PartitionNumber $part.PartitionNumber).SizeMax
    if ($max - $part.Size -gt 100MB) {
        Resize-Partition -DiskNumber $part.DiskNumber -PartitionNumber $part.PartitionNumber -Size $max
        "{0}: extended to {1:N1} GiB" -f $part.DriveLetter, ($max / 1GB)
    }
}
