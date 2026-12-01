#Requires -Version 5.1
#Requires -RunAsAdministrator
#Requires -Modules Storage
<#
.SYNOPSIS
    Creates a mirrored, thin-provisioned ReFS volume with deduplication on SRV-FS01.

.DESCRIPTION
    Pools all poolable physical disks into Pool1, creates a two-way mirror thin
    virtual disk named Data, initializes it as GPT, creates a partition with the
    requested drive letter, formats it ReFS and enables Data Deduplication
    (usage type Default, minimum file age configurable).

.PARAMETER PoolName
    Storage pool friendly name. Default Pool1.

.PARAMETER DriveLetter
    Drive letter for the new volume. Default E.

.PARAMETER SizeGB
    Virtual disk size in GB (thin, can exceed physical capacity).

.PARAMETER MinimumFileAgeDays
    Dedup minimum file age. 0 is useful in the lab to see savings immediately.

.EXAMPLE
    .\New-LabStorageVolume.ps1 -DriveLetter E -SizeGB 80 -WhatIf

.NOTES
    Lab: win-lab-04-01-ntfs-fsrm-abe. Destroys nothing that is not already poolable (raw, unpartitioned) disk.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidatePattern('^[A-Za-z0-9-]{1,32}$')]
    [string]$PoolName = 'Pool1',

    [ValidatePattern('^[D-Zd-z]$')]
    [string]$DriveLetter = 'E',

    [ValidateRange(10, 4096)]
    [int]$SizeGB = 80,

    [ValidateRange(0, 30)]
    [int]$MinimumFileAgeDays = 0
)

$ErrorActionPreference = 'Stop'

$pool = Get-StoragePool -FriendlyName $PoolName -ErrorAction SilentlyContinue
if (-not $pool) {
    $disks = Get-PhysicalDisk -CanPool $true
    if (@($disks).Count -lt 2) { throw 'A two-way mirror needs at least two poolable disks.' }
    if ($PSCmdlet.ShouldProcess($PoolName, "Create storage pool from $(@($disks).Count) disks")) {
        $subsystem = Get-StorageSubSystem -FriendlyName 'Windows Storage*'
        $pool = New-StoragePool -FriendlyName $PoolName -StorageSubSystemUniqueId $subsystem.UniqueId -PhysicalDisks $disks
    }
}

if (-not (Get-VirtualDisk -FriendlyName 'Data' -ErrorAction SilentlyContinue)) {
    if ($PSCmdlet.ShouldProcess('Data', "Create two-way mirror thin virtual disk ($SizeGB GB) and ReFS volume ${DriveLetter}:")) {
        $vd = New-VirtualDisk -StoragePoolFriendlyName $PoolName -FriendlyName 'Data' -ResiliencySettingName Mirror `
            -NumberOfDataCopies 2 -ProvisioningType Thin -Size ($SizeGB * 1GB)
        $vd | Get-Disk | Initialize-Disk -PartitionStyle GPT -PassThru |
            New-Partition -DriveLetter $DriveLetter -UseMaximumSize |
            Format-Volume -FileSystem ReFS -NewFileSystemLabel 'Data' -Confirm:$false | Out-Null
    }
}

if (-not (Get-WindowsFeature -Name FS-Data-Deduplication).Installed) {
    if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Install Data Deduplication')) {
        Install-WindowsFeature -Name FS-Data-Deduplication | Out-Null
    }
}
if ($PSCmdlet.ShouldProcess("${DriveLetter}:", "Enable dedup (Default, MinimumFileAgeDays $MinimumFileAgeDays)")) {
    if (-not (Get-DedupVolume -Volume "${DriveLetter}:" -ErrorAction SilentlyContinue)) {
        Enable-DedupVolume -Volume "${DriveLetter}:" -UsageType Default | Out-Null
    }
    Set-DedupVolume -Volume "${DriveLetter}:" -MinimumFileAgeDays $MinimumFileAgeDays
}

Get-VirtualDisk | Format-Table FriendlyName, ResiliencySettingName, NumberOfDataCopies, ProvisioningType, HealthStatus -AutoSize
Get-Volume -DriveLetter $DriveLetter -ErrorAction SilentlyContinue | Format-Table DriveLetter, FileSystem, Size, SizeRemaining -AutoSize
