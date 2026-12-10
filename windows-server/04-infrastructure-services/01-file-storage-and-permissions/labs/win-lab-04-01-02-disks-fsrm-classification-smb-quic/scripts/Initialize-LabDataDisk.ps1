#Requires -Version 5.1
#Requires -RunAsAdministrator
#Requires -Modules Storage
<#
.SYNOPSIS
    Lays out the two new data disks of SRV-FS02 (lab 04-01-02): GPT, drive letter F:, mount point, later extension.

.DESCRIPTION
    - Data disk   : online, GPT, a 12 GB partition as F: (NTFS, label Data, 4 KB clusters). With -ExtendData the
                    partition is grown to the maximum supported size (Get-PartitionSupportedSize / Resize-Partition).
    - Archive disk: online, GPT, one partition without drive letter, ReFS (label Archive), mounted at C:\Mounts\Archive
                    with Add-PartitionAccessPath.
    Only RAW disks are initialised; a disk that already has a partition style is left alone. Honours -WhatIf.

.PARAMETER DataDiskNumber
    Disk number of the 20 GB disk (see Get-Disk).

.PARAMETER ArchiveDiskNumber
    Disk number of the 10 GB disk.

.PARAMETER InitialSizeGB
    Size of the first F: partition (default 12) - leaves room to practise Resize-Partition.

.PARAMETER ExtendData
    Only extend F: to the maximum size.

.EXAMPLE
    Get-Disk | Format-Table Number, FriendlyName, Size, PartitionStyle, OperationalStatus
    .\Initialize-LabDataDisk.ps1 -DataDiskNumber 1 -ArchiveDiskNumber 2 -WhatIf

.EXAMPLE
    .\Initialize-LabDataDisk.ps1 -DataDiskNumber 1 -ArchiveDiskNumber 2 -ExtendData

.NOTES
    Lab: win-lab-04-01-02-disks-fsrm-classification-smb-quic. Static review only - not executed on an emulator.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory)] [int]$DataDiskNumber,
    [Parameter(Mandatory)] [int]$ArchiveDiskNumber,
    [ValidateRange(2, 18)] [int]$InitialSizeGB = 12,
    [switch]$ExtendData
)

$ErrorActionPreference = 'Stop'

if ($ExtendData) {
    $max = (Get-PartitionSupportedSize -DriveLetter F).SizeMax
    if ($PSCmdlet.ShouldProcess('F:', "Resize partition to $([math]::Round($max / 1GB, 1)) GB")) {
        Resize-Partition -DriveLetter F -Size $max
    }
    Get-Volume -DriveLetter F | Format-Table DriveLetter, FileSystem, Size, SizeRemaining
    return
}

function Initialize-LabRawDisk {
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
    param([int]$Number)
    $disk = Get-Disk -Number $Number
    if ($disk.IsOffline -and $PSCmdlet.ShouldProcess("Disk $Number", 'Bring online')) { Set-Disk -Number $Number -IsOffline $false }
    if ($disk.IsReadOnly -and $PSCmdlet.ShouldProcess("Disk $Number", 'Clear read-only')) { Set-Disk -Number $Number -IsReadOnly $false }
    if ($disk.PartitionStyle -eq 'RAW') {
        if ($PSCmdlet.ShouldProcess("Disk $Number ($([math]::Round($disk.Size / 1GB)) GB)", 'Initialize as GPT')) {
            Initialize-Disk -Number $Number -PartitionStyle GPT
        }
        return $true
    }
    Write-Warning "Disk $Number already has partition style $($disk.PartitionStyle) - left unchanged."
    return $false
}

if (Initialize-LabRawDisk -Number $DataDiskNumber) {
    if ($PSCmdlet.ShouldProcess("Disk $DataDiskNumber", "Create $InitialSizeGB GB partition F: and format NTFS")) {
        New-Partition -DiskNumber $DataDiskNumber -Size ($InitialSizeGB * 1GB) -DriveLetter F |
            Format-Volume -FileSystem NTFS -NewFileSystemLabel 'Data' -AllocationUnitSize 4096 -Confirm:$false | Out-Null
    }
}

if (Initialize-LabRawDisk -Number $ArchiveDiskNumber) {
    $mount = 'C:\Mounts\Archive'
    if ($PSCmdlet.ShouldProcess("Disk $ArchiveDiskNumber", "Create ReFS volume mounted at $mount")) {
        New-Item -Path $mount -ItemType Directory -Force | Out-Null
        $p = New-Partition -DiskNumber $ArchiveDiskNumber -UseMaximumSize
        $p | Format-Volume -FileSystem ReFS -NewFileSystemLabel 'Archive' -Confirm:$false | Out-Null
        Add-PartitionAccessPath -DiskNumber $ArchiveDiskNumber -PartitionNumber $p.PartitionNumber -AccessPath $mount
    }
}

Get-Partition | Where-Object DiskNumber -in $DataDiskNumber, $ArchiveDiskNumber |
    Format-Table DiskNumber, PartitionNumber, DriveLetter, @{ n = 'SizeGB'; e = { [math]::Round($_.Size / 1GB, 1) } }, AccessPaths -AutoSize
