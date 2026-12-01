#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Configures SRV-ISCSI01 as the iSCSI target for labs 04-03 and 04-05.

.DESCRIPTION
    - Installs the iSCSI Target Server role.
    - Disables the iSCSI listener on the management IP.
    - Creates a dynamic data LUN and a fixed witness LUN (VHDX).
    - Creates target 'cluster-target' restricted to the given initiator IQNs.
    - Maps both LUNs and enables one-way CHAP with a credential from Get-Credential.

.PARAMETER ManagementIP
    Management address on which iSCSI must not listen.

.PARAMETER InitiatorIqn
    IQNs allowed to log in.

.PARAMETER LunFolder
    Folder for the VHDX files. Default E:\iSCSI.

.PARAMETER DataSizeGB
    Size of the data LUN. Default 40.

.PARAMETER ChapCredential
    CHAP user name + secret (12-16 characters). Prompted for if omitted.

.EXAMPLE
    .\Initialize-LabIscsiTarget.ps1 -ManagementIP 10.0.100.50 -InitiatorIqn 'iqn.1991-05.com.microsoft:srv-cln01.corp.example.com' -WhatIf

.NOTES
    Lab: win-lab-04-03-iscsi-mpio. Static review only.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][ipaddress]$ManagementIP,
    [Parameter(Mandatory)][ValidateCount(1, 8)][ValidatePattern('^iqn\.\d{4}-\d{2}\.[a-z0-9.-]+(:.+)?$')][string[]]$InitiatorIqn,
    [ValidatePattern('^[A-Za-z]:\\')][string]$LunFolder = 'E:\iSCSI',
    [ValidateRange(5, 2048)][int]$DataSizeGB = 40,
    [System.Management.Automation.PSCredential]
    [System.Management.Automation.Credential()]
    $ChapCredential = [System.Management.Automation.PSCredential]::Empty
)

$ErrorActionPreference = 'Stop'
$targetName = 'cluster-target'

if (-not (Get-WindowsFeature -Name FS-iSCSITarget-Server).Installed) {
    if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Install iSCSI Target Server')) {
        Install-WindowsFeature -Name FS-iSCSITarget-Server -IncludeManagementTools | Out-Null
    }
}
Import-Module IscsiTarget

if ($PSCmdlet.ShouldProcess($ManagementIP.IPAddressToString, 'Disable iSCSI listener on management IP')) {
    Set-IscsiTargetServerSetting -IP $ManagementIP.IPAddressToString -Enable $false
}

if (-not (Test-Path -Path $LunFolder) -and $PSCmdlet.ShouldProcess($LunFolder, 'Create folder')) {
    New-Item -Path $LunFolder -ItemType Directory | Out-Null
}

$luns = @(
    @{ Path = Join-Path $LunFolder 'Data1.vhdx'; Size = [uint64]$DataSizeGB * 1GB; Fixed = $false },
    @{ Path = Join-Path $LunFolder 'Witness.vhdx'; Size = [uint64]1GB; Fixed = $true }
)
foreach ($lun in $luns) {
    if (-not (Get-IscsiVirtualDisk -Path $lun.Path -ErrorAction SilentlyContinue)) {
        if ($PSCmdlet.ShouldProcess($lun.Path, "Create iSCSI virtual disk ($($lun.Size / 1GB) GB, fixed=$($lun.Fixed))")) {
            if ($lun.Fixed) { New-IscsiVirtualDisk -Path $lun.Path -SizeBytes $lun.Size -UseFixed | Out-Null }
            else { New-IscsiVirtualDisk -Path $lun.Path -SizeBytes $lun.Size | Out-Null }
        }
    }
}

$ids = $InitiatorIqn | ForEach-Object { "IQN:$_" }
if (-not (Get-IscsiServerTarget -TargetName $targetName -ErrorAction SilentlyContinue)) {
    if ($PSCmdlet.ShouldProcess($targetName, "Create target for $($InitiatorIqn.Count) initiator(s)")) {
        New-IscsiServerTarget -TargetName $targetName -InitiatorIds $ids | Out-Null
    }
}
elseif ($PSCmdlet.ShouldProcess($targetName, 'Replace initiator ACL')) {
    Set-IscsiServerTarget -TargetName $targetName -InitiatorIds $ids
}

foreach ($lun in $luns) {
    $mapped = (Get-IscsiServerTarget -TargetName $targetName -ErrorAction SilentlyContinue).LunMappings |
        Where-Object Path -eq $lun.Path
    if (-not $mapped -and $PSCmdlet.ShouldProcess($lun.Path, "Map to $targetName")) {
        Add-IscsiVirtualDiskTargetMapping -TargetName $targetName -Path $lun.Path
    }
}

if ($PSCmdlet.ShouldProcess($targetName, 'Enable one-way CHAP')) {
    if ($ChapCredential -eq [System.Management.Automation.PSCredential]::Empty) {
        $ChapCredential = Get-Credential -UserName 'cluster-initiators' -Message 'CHAP secret (12-16 characters)'
    }
    $len = $ChapCredential.GetNetworkCredential().Password.Length
    if ($len -lt 12 -or $len -gt 16) { throw 'The Microsoft initiator requires a CHAP secret of 12-16 characters.' }
    Set-IscsiServerTarget -TargetName $targetName -EnableChap $true -Chap $ChapCredential
}

Get-IscsiServerTarget | Format-List TargetName, TargetIqn, Status, InitiatorIds, EnableChap
