#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Connects SRV-APP01 to app-target over one storage path and creates volume G:.

.DESCRIPTION
    - Sets the Microsoft iSCSI Initiator Service (MSiSCSI) to Automatic and starts it.
    - Adds the target portal bound to the local storage address.
    - Logs in to the target with a persistent session (reconnects after reboot).
    - Initializes the new iSCSI disk as GPT, creates one partition and formats it (NTFS or ReFS).
    - Optionally adds a folder mount point in addition to the drive letter.

.PARAMETER TargetPortal
    Storage address of SRV-ISCSI01. Default 10.0.110.50.

.PARAMETER InitiatorPortal
    Local storage address of SRV-APP01. Default 10.0.110.73.

.PARAMETER FileSystem
    NTFS or ReFS. Default ReFS.

.PARAMETER DriveLetter
    Drive letter for the volume. Default G.

.PARAMETER MountFolder
    Optional empty NTFS folder (for example C:\Mounts\App1) used as an extra access path.

.EXAMPLE
    .\Connect-LabBasicIscsiDisk.ps1 -FileSystem ReFS -MountFolder C:\Mounts\App1 -WhatIf

.NOTES
    Lab: win-lab-04-03-02-iscsi-target-basics. Static review only - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ipaddress]$TargetPortal = '10.0.110.50',
    [ipaddress]$InitiatorPortal = '10.0.110.73',
    [ValidateSet('NTFS', 'ReFS')][string]$FileSystem = 'ReFS',
    [ValidatePattern('^[D-Z]$')][string]$DriveLetter = 'G',
    [ValidatePattern('^[A-Za-z]:\\.+')][string]$MountFolder
)

$ErrorActionPreference = 'Stop'

if ($PSCmdlet.ShouldProcess('MSiSCSI', 'Set startup type Automatic and start')) {
    Set-Service -Name MSiSCSI -StartupType Automatic
    Start-Service -Name MSiSCSI
}

$portal = Get-IscsiTargetPortal -ErrorAction SilentlyContinue |
    Where-Object TargetPortalAddress -eq $TargetPortal.IPAddressToString
if (-not $portal -and $PSCmdlet.ShouldProcess($TargetPortal.IPAddressToString, 'Add target portal')) {
    New-IscsiTargetPortal -TargetPortalAddress $TargetPortal.IPAddressToString `
        -InitiatorPortalAddress $InitiatorPortal.IPAddressToString | Out-Null
}

$target = Get-IscsiTarget -ErrorAction SilentlyContinue | Where-Object NodeAddress -like '*app-target*'
if (-not $target) {
    Write-Warning 'app-target not discovered: check the target ACL (initiator IQN) and TCP 3260 reachability.'
    return
}
if (-not $target.IsConnected -and $PSCmdlet.ShouldProcess($target.NodeAddress, 'Connect persistent session')) {
    Connect-IscsiTarget -NodeAddress $target.NodeAddress -TargetPortalAddress $TargetPortal.IPAddressToString `
        -InitiatorPortalAddress $InitiatorPortal.IPAddressToString -IsPersistent $true | Out-Null
}

$session = Get-IscsiSession -ErrorAction SilentlyContinue | Where-Object TargetNodeAddress -like '*app-target*'
$disk = if ($session) { $session | Get-Disk } else { $null }
if ($disk -and $disk.PartitionStyle -eq 'RAW') {
    if ($PSCmdlet.ShouldProcess("Disk $($disk.Number)", "Initialize GPT and format $FileSystem as ${DriveLetter}:")) {
        $disk | Set-Disk -IsOffline $false
        $disk | Initialize-Disk -PartitionStyle GPT
        $part = $disk | New-Partition -UseMaximumSize -DriveLetter $DriveLetter
        $part | Format-Volume -FileSystem $FileSystem -NewFileSystemLabel App1 -Confirm:$false | Out-Null
    }
}

if ($MountFolder) {
    if (-not (Test-Path -Path $MountFolder) -and $PSCmdlet.ShouldProcess($MountFolder, 'Create mount folder')) {
        New-Item -Path $MountFolder -ItemType Directory | Out-Null
    }
    if ($PSCmdlet.ShouldProcess($MountFolder, "Add access path for ${DriveLetter}:")) {
        Add-PartitionAccessPath -DriveLetter $DriveLetter -AccessPath $MountFolder
    }
}

Get-IscsiSession -ErrorAction SilentlyContinue |
    Format-Table TargetNodeAddress, InitiatorPortalAddress, IsConnected, IsPersistent
Get-Volume -DriveLetter $DriveLetter -ErrorAction SilentlyContinue |
    Format-Table DriveLetter, FileSystem, FileSystemLabel, Size, SizeRemaining
