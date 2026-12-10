#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Builds a single-path iSCSI target on SRV-ISCSI01 for lab win-lab-04-03-02-iscsi-target-basics.

.DESCRIPTION
    - Installs the iSCSI Target Server role service (FS-iSCSITarget-Server).
    - Keeps the iSCSI listener only on the storage address (disables it on the management address).
    - Creates one dynamically expanding VHDX LUN.
    - Creates target 'app-target' whose access list contains only the given initiator IQN.
    - Maps the LUN to the target.
    No CHAP in this fundamentals lab (CHAP is added in win-lab-04-03-iscsi-mpio).

.PARAMETER ManagementIP
    Management address on which the target must not listen.

.PARAMETER InitiatorIqn
    IQN of SRV-APP01 (read it on the initiator with (Get-InitiatorPort).NodeAddress).

.PARAMETER LunPath
    Full path of the VHDX file. Default E:\iSCSI\App1.vhdx.

.PARAMETER SizeGB
    LUN size in GB. Default 20.

.EXAMPLE
    .\New-LabBasicIscsiTarget.ps1 -ManagementIP 10.0.100.50 -InitiatorIqn 'iqn.1991-05.com.microsoft:srv-app01.corp.example.com' -WhatIf

.NOTES
    Lab: win-lab-04-03-02-iscsi-target-basics. Static review only - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][ipaddress]$ManagementIP,
    [Parameter(Mandatory)][ValidatePattern('^iqn\.\d{4}-\d{2}\.[a-z0-9.-]+(:.+)?$')][string]$InitiatorIqn,
    [ValidatePattern('^[A-Za-z]:\\.+\.vhdx$')][string]$LunPath = 'E:\iSCSI\App1.vhdx',
    [ValidateRange(1, 2048)][int]$SizeGB = 20
)

$ErrorActionPreference = 'Stop'
$targetName = 'app-target'

if (-not (Get-WindowsFeature -Name FS-iSCSITarget-Server).Installed) {
    if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Install iSCSI Target Server')) {
        Install-WindowsFeature -Name FS-iSCSITarget-Server -IncludeManagementTools | Out-Null
    }
}
Import-Module IscsiTarget

if ($PSCmdlet.ShouldProcess($ManagementIP.IPAddressToString, 'Disable iSCSI listener on management IP')) {
    Set-IscsiTargetServerSetting -IP $ManagementIP.IPAddressToString -Enable $false
}

$folder = Split-Path -Path $LunPath -Parent
if (-not (Test-Path -Path $folder) -and $PSCmdlet.ShouldProcess($folder, 'Create folder')) {
    New-Item -Path $folder -ItemType Directory | Out-Null
}

if (-not (Get-IscsiVirtualDisk -Path $LunPath -ErrorAction SilentlyContinue)) {
    if ($PSCmdlet.ShouldProcess($LunPath, "Create dynamic iSCSI virtual disk ($SizeGB GB)")) {
        New-IscsiVirtualDisk -Path $LunPath -SizeBytes ([uint64]$SizeGB * 1GB) -Description 'Lab 04-03-02 application LUN' | Out-Null
    }
}

if (-not (Get-IscsiServerTarget -TargetName $targetName -ErrorAction SilentlyContinue)) {
    if ($PSCmdlet.ShouldProcess($targetName, "Create target allowing $InitiatorIqn")) {
        New-IscsiServerTarget -TargetName $targetName -InitiatorIds "IQN:$InitiatorIqn" | Out-Null
    }
}

$mapped = (Get-IscsiServerTarget -TargetName $targetName -ErrorAction SilentlyContinue).LunMappings |
    Where-Object Path -eq $LunPath
if (-not $mapped -and $PSCmdlet.ShouldProcess($LunPath, "Map to $targetName")) {
    Add-IscsiVirtualDiskTargetMapping -TargetName $targetName -Path $LunPath
}

Get-IscsiServerTarget -TargetName $targetName -ErrorAction SilentlyContinue |
    Format-List TargetName, TargetIqn, Status, InitiatorIds, LunMappings
