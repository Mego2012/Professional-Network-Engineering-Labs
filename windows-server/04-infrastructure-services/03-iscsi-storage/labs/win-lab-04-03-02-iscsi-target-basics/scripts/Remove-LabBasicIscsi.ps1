#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Removes the objects created by lab win-lab-04-03-02-iscsi-target-basics.

.DESCRIPTION
    -Role Initiator (SRV-APP01): removes the mount point, takes the disk offline, removes the persistent
    login, disconnects the session and removes the portal.
    -Role Target (SRV-ISCSI01): removes target app-target, the iSCSI virtual disk object and (with
    -DeleteVhdx) the VHDX file, and re-enables the listener on the management IP.
    Run the initiator part first.

.PARAMETER Role
    Initiator or Target.

.PARAMETER LunPath
    VHDX path used on the target. Default E:\iSCSI\App1.vhdx.

.PARAMETER ManagementIP
    Target management IP whose listener is re-enabled. Default 10.0.100.50.

.PARAMETER MountFolder
    Mount folder to remove on the initiator. Default C:\Mounts\App1.

.PARAMETER DeleteVhdx
    Also delete the VHDX file (data loss).

.EXAMPLE
    .\Remove-LabBasicIscsi.ps1 -Role Initiator -WhatIf

.NOTES
    Lab: win-lab-04-03-02-iscsi-target-basics. Static review only - not executed.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory)][ValidateSet('Initiator', 'Target')][string]$Role,
    [ValidatePattern('^[A-Za-z]:\\.+\.vhdx$')][string]$LunPath = 'E:\iSCSI\App1.vhdx',
    [ipaddress]$ManagementIP = '10.0.100.50',
    [string]$MountFolder = 'C:\Mounts\App1',
    [switch]$DeleteVhdx
)

$ErrorActionPreference = 'Stop'

if ($Role -eq 'Initiator') {
    $session = Get-IscsiSession -ErrorAction SilentlyContinue | Where-Object TargetNodeAddress -like '*app-target*'
    if ($session) {
        $disk = $session | Get-Disk
        if ((Test-Path -Path $MountFolder) -and $PSCmdlet.ShouldProcess($MountFolder, 'Remove access path')) {
            $disk | Get-Partition | Where-Object { $_.AccessPaths -contains "$MountFolder\" } |
                Remove-PartitionAccessPath -AccessPath $MountFolder
        }
        if ($PSCmdlet.ShouldProcess("Disk $($disk.Number)", 'Set offline')) { $disk | Set-Disk -IsOffline $true }
        if ($PSCmdlet.ShouldProcess($session.TargetNodeAddress, 'Unregister persistent login and disconnect')) {
            if ($session.IsPersistent) { $session | Unregister-IscsiSession }
            Disconnect-IscsiTarget -NodeAddress $session.TargetNodeAddress -Confirm:$false
        }
    }
    Get-IscsiTargetPortal -ErrorAction SilentlyContinue | ForEach-Object {
        if ($PSCmdlet.ShouldProcess($_.TargetPortalAddress, 'Remove target portal')) {
            Remove-IscsiTargetPortal -TargetPortalAddress $_.TargetPortalAddress -Confirm:$false
        }
    }
}
else {
    if ((Get-IscsiServerTarget -TargetName app-target -ErrorAction SilentlyContinue) -and
        $PSCmdlet.ShouldProcess('app-target', 'Remove iSCSI target')) {
        Remove-IscsiServerTarget -TargetName app-target
    }
    if ((Get-IscsiVirtualDisk -Path $LunPath -ErrorAction SilentlyContinue) -and
        $PSCmdlet.ShouldProcess($LunPath, 'Remove iSCSI virtual disk object')) {
        Remove-IscsiVirtualDisk -Path $LunPath
    }
    if ($DeleteVhdx -and (Test-Path -Path $LunPath) -and $PSCmdlet.ShouldProcess($LunPath, 'Delete VHDX file')) {
        Remove-Item -Path $LunPath
    }
    if ($PSCmdlet.ShouldProcess($ManagementIP.IPAddressToString, 'Re-enable iSCSI listener')) {
        Set-IscsiTargetServerSetting -IP $ManagementIP.IPAddressToString -Enable $true
    }
}
