<#
.SYNOPSIS
    Compares the logical size of Veeam backup files with the real space used on their volume.

.DESCRIPTION
    For every repository folder given in -Path, counts full (.vbk), forward incremental (.vib) and reverse
    incremental (.vrb) files, sums their logical size and compares it with the space used on the volume.
    On ReFS (and XFS) with fast clone, synthetic fulls share blocks with earlier files, so VolumeUsedGB is lower
    than SumFilesGB. Use one dedicated volume per repository: VolumeUsedGB counts everything on that volume.
    Read-only. Add -Detail to list every file.

.PARAMETER Path
    One or more local repository folders on the backup server or a Windows repository.

.EXAMPLE
    .\Measure-VbrBackupChain.ps1 -Path 'E:\Backups', 'F:\Backups' | Format-Table -AutoSize

.EXAMPLE
    .\Measure-VbrBackupChain.ps1 -Path 'E:\Backups' -Detail | Format-Table -AutoSize

.NOTES
    Lab: vbr-lab-02-02-backup-chains-and-3-2-1-1-0-baseline. Validation status: static review (not executed).
    Uses only Windows storage cmdlets (Get-Item, Get-ChildItem, Get-Volume); no Veeam cmdlets needed.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string[]]$Path,
    [switch]$Detail
)

$ErrorActionPreference = 'Stop'

foreach ($folder in $Path) {
    $files = @(Get-ChildItem -Path $folder -Recurse -File -Include *.vbk, *.vib, *.vrb, *.vbm)
    if ($Detail) {
        $files | Sort-Object LastWriteTime |
            Select-Object @{ n = 'Folder'; e = { $folder } }, Name, Extension,
                @{ n = 'SizeGB'; e = { [math]::Round($_.Length / 1GB, 2) } }, LastWriteTime
        continue
    }
    $drive = (Get-Item $folder).PSDrive.Name
    $vol = Get-Volume -DriveLetter $drive
    $sum = ($files | Measure-Object -Property Length -Sum).Sum
    $used = $vol.Size - $vol.SizeRemaining
    [pscustomobject]@{
        Folder       = $folder
        Volume       = $drive
        FileSystem   = $vol.FileSystemType
        Fulls        = @($files | Where-Object Extension -eq '.vbk').Count
        Incrementals = @($files | Where-Object Extension -in '.vib', '.vrb').Count
        SumFilesGB   = [math]::Round($sum / 1GB, 1)
        VolumeUsedGB = [math]::Round($used / 1GB, 1)
        SavedGB      = [math]::Round([math]::Max(0, $sum - $used) / 1GB, 1)
    }
}
