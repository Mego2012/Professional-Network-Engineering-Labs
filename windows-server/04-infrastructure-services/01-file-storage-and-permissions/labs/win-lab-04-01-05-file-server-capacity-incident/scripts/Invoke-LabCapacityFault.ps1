#Requires -RunAsAdministrator
<#
.SYNOPSIS
    ANSWER KEY - builds the healthy baseline and injects the six faults of win-lab-04-01-05 on SRV-FS03.
.DESCRIPTION
    -Baseline creates: mirror space Data (D:, NTFS, dedup Default, FSRM quota 4 GB hard on D:\Exports),
    VM library V: (20 GB disk), log volume mounted at D:\Mounts\Logs (8 GB disk), sample data.
    Faults (host-side step for F1 is printed, not executed):
      F1 Disk failure in the Data mirror (remove one pool VHDX on the Hyper-V host)
      F2 2 GB of data deduplicated, then deleted; garbage collection schedule disabled
      F3 FSRM quota on D:\Exports lowered to 1 GB hard
      F4 V: reformatted NTFS with 4 KB clusters (instead of ReFS 64 KB)
      F5 Mount point D:\Mounts\Logs removed; the 'LogWriter' task now writes into C:\Mounts\Logs
      F6 A 1 GB 'Tools' partition created directly after V:, so V: cannot be extended
    Supports -WhatIf. Lab disks only.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [switch] $Baseline,
    [ValidateSet('F1', 'F2', 'F3', 'F4', 'F5', 'F6')] [string[]] $Fault
)
$ErrorActionPreference = 'Stop'

if ($Baseline -and $PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Build healthy baseline')) {
    Install-WindowsFeature FS-Data-Deduplication, FS-Resource-Manager -IncludeManagementTools | Out-Null
    $pd = Get-PhysicalDisk -CanPool $true | Sort-Object Size | Select-Object -First 3
    New-StoragePool -FriendlyName DataPool -StorageSubSystemFriendlyName 'Windows Storage*' -PhysicalDisks $pd | Out-Null
    New-Volume -StoragePoolFriendlyName DataPool -FriendlyName Data -ResiliencySettingName Mirror -FileSystem NTFS -DriveLetter D -UseMaximumSize | Out-Null
    Enable-DedupVolume D: -UsageType Default | Out-Null; Set-DedupVolume D: -MinimumFileAgeDays 0
    New-Item D:\Exports, D:\Mounts\Logs -ItemType Directory -Force | Out-Null
    New-FsrmQuota -Path D:\Exports -Size 4GB -Description 'Nightly export' | Out-Null
    $lib = Get-Disk | Where-Object { $_.PartitionStyle -eq 'RAW' -and $_.Size -ge 19GB } | Select-Object -First 1
    $lib | Initialize-Disk -PartitionStyle GPT -PassThru | New-Partition -Size 15GB -DriveLetter V | Format-Volume -FileSystem ReFS -AllocationUnitSize 65536 -NewFileSystemLabel VMLib | Out-Null
    $log = Get-Disk | Where-Object { $_.PartitionStyle -eq 'RAW' -and $_.Size -lt 9GB } | Select-Object -First 1
    $p = $log | Initialize-Disk -PartitionStyle GPT -PassThru | New-Partition -UseMaximumSize
    $p | Format-Volume -FileSystem NTFS -NewFileSystemLabel Logs | Out-Null
    $p | Add-PartitionAccessPath -AccessPath D:\Mounts\Logs
    $act = New-ScheduledTaskAction -Execute powershell.exe -Argument '-NoProfile -Command "Add-Content D:\Mounts\Logs\app.log (Get-Date -Format o)"'
    Register-ScheduledTask LogWriter -Action $act -Trigger (New-ScheduledTaskTrigger -Once -At (Get-Date) -RepetitionInterval (New-TimeSpan -Minutes 1)) -User SYSTEM -Force | Out-Null
}

foreach ($f in $Fault) {
    switch ($f) {
        'F1' { Write-Output 'F1 (Hyper-V host): Remove-VMHardDiskDrive one of the three DataPool disks from SRV-FS03.' }
        'F2' {
            if ($PSCmdlet.ShouldProcess('D:', 'Dedup 2 GB, delete it, disable GC schedules')) {
                New-Item D:\Old -ItemType Directory -Force | Out-Null
                $chunk = New-Object byte[] 64MB
                1..32 | ForEach-Object {
                    [Security.Cryptography.RandomNumberGenerator]::Fill($chunk)    # unique content -> 2 GB in the chunk store
                    [IO.File]::WriteAllBytes("D:\Old\blob$_.bin", $chunk)
                }
                Start-DedupJob D: -Type Optimization -Wait | Out-Null
                Remove-Item D:\Old -Recurse -Force
                Get-DedupSchedule | Where-Object Type -eq GarbageCollection | Set-DedupSchedule -Enabled $false
            }
        }
        'F3' { if ($PSCmdlet.ShouldProcess('D:\Exports', 'Quota 1 GB hard')) { Set-FsrmQuota -Path D:\Exports -Size 1GB -SoftLimit:$false } }
        'F4' {
            if ($PSCmdlet.ShouldProcess('V:', 'Reformat NTFS 4 KB (lab data lost)')) {
                Format-Volume -DriveLetter V -FileSystem NTFS -AllocationUnitSize 4096 -NewFileSystemLabel VMLib -Force | Out-Null
            }
        }
        'F5' {
            if ($PSCmdlet.ShouldProcess('D:\Mounts\Logs', 'Remove access path; LogWriter writes to C:')) {
                $p = Get-Partition | Where-Object { $_.AccessPaths -contains 'D:\Mounts\Logs\' }
                $p | Remove-PartitionAccessPath -AccessPath D:\Mounts\Logs
                $act = New-ScheduledTaskAction -Execute powershell.exe -Argument '-NoProfile -Command "New-Item C:\Mounts\Logs -ItemType Directory -Force | Out-Null; Add-Content C:\Mounts\Logs\app.log (Get-Date -Format o)"'
                Set-ScheduledTask LogWriter -Action $act | Out-Null
            }
        }
        'F6' {
            $disk = (Get-Partition -DriveLetter V).DiskNumber
            if ($PSCmdlet.ShouldProcess("Disk $disk", 'Create 1 GB Tools partition after V:')) {
                New-Partition -DiskNumber $disk -Size 1GB -DriveLetter T | Format-Volume -FileSystem NTFS -NewFileSystemLabel Tools | Out-Null
            }
        }
    }
    Write-Output "Injected $f"
}
