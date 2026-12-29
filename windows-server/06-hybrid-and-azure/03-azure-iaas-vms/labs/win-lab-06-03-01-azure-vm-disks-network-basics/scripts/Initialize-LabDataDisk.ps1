<#
.SYNOPSIS
    In-guest script for vm-ws01: initializes every RAW data disk as GPT, creates one NTFS volume per disk.

.DESCRIPTION
    Designed to be sent with Invoke-AzVMRunCommand -ScriptPath (runs as SYSTEM through the VM agent).
    Skips disks that are already initialized, so it is safe to run again after adding more disks.
    Drive letters start at F (D is reserved for a temp disk on sizes that have one).

.NOTES
    Lab: win-lab-06-03-01-azure-vm-disks-network-basics. Static review only - not executed.
#>
$ErrorActionPreference = 'Stop'
$letters = [char[]]('FGHIJKLMNOPQRSTUVWXYZ')
$used = (Get-Volume | Where-Object DriveLetter).DriveLetter

foreach ($disk in Get-Disk | Where-Object PartitionStyle -eq 'RAW' | Sort-Object Number) {
    $letter = $letters | Where-Object { $_ -notin $used } | Select-Object -First 1
    Initialize-Disk -Number $disk.Number -PartitionStyle GPT
    $part = New-Partition -DiskNumber $disk.Number -UseMaximumSize -DriveLetter $letter
    Format-Volume -Partition $part -FileSystem NTFS -NewFileSystemLabel ("Data{0}" -f $disk.Number) -Confirm:$false | Out-Null
    $used += $letter
    "Disk {0} ({1:N0} GiB) -> {2}:" -f $disk.Number, ($disk.Size / 1GB), $letter
}
Get-Volume | Where-Object DriveLetter | Sort-Object DriveLetter |
    Format-Table DriveLetter, FileSystemLabel, @{ n = 'SizeGiB'; e = { [math]::Round($_.Size / 1GB, 1) } } -AutoSize | Out-String
