<#
.SYNOPSIS
    Builds SRV-ISCSI01 as the shared-storage iSCSI target for the file-server cluster
    (project 09-windows-server-high-availability).

.DESCRIPTION
    - Installs the iSCSI Target Server role (FS-iSCSITarget-Server).
    - Creates two VHDX-backed LUNs on the data volume:
          Witness.vhdx  1 GB   (cluster disk witness)
          Data01.vhdx   100 GB (clustered file server data)
    - Creates target "fsclu01" that only accepts the IQNs of SRV-FSN01 and SRV-FSN02
      (InitiatorIds by IQN) and maps both LUNs to it.
    - Binds the iSCSI portal to the two storage addresses only (10.0.110.30, 10.0.111.30),
      not to the management address, so storage traffic never uses VLAN 100.
    - Enables mutual CHAP when -ChapCredential is supplied (Get-Credential).

    In production use a dedicated SAN or Storage Spaces Direct; a single Windows
    iSCSI target is itself a single point of failure (documented in README section 9).

    Static review only - not executed on an emulator.

.EXAMPLE
    .\Install-IscsiTargetServer.ps1 -WhatIf

.EXAMPLE
    .\Install-IscsiTargetServer.ps1 -ChapCredential (Get-Credential -Message 'CHAP user + 12-16 char secret')
#>
#Requires -Version 5.1
#Requires -RunAsAdministrator
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
param(
    [ValidateNotNullOrEmpty()][string]$LunPath = 'E:\iSCSIVirtualDisks',
    [ValidateNotNullOrEmpty()][string]$TargetName = 'fsclu01',
    [ValidateNotNullOrEmpty()][string[]]$InitiatorIqn = @(
        'iqn.1991-05.com.microsoft:srv-fsn01.corp.example.com',
        'iqn.1991-05.com.microsoft:srv-fsn02.corp.example.com'),
    [ValidateNotNullOrEmpty()][string[]]$PortalAddress = @('10.0.110.30', '10.0.111.30'),
    [System.Management.Automation.PSCredential]$ChapCredential
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if (-not (Get-WindowsFeature -Name FS-iSCSITarget-Server).Installed -and
    $PSCmdlet.ShouldProcess('FS-iSCSITarget-Server', 'Install role')) {
    Install-WindowsFeature -Name FS-iSCSITarget-Server -IncludeManagementTools | Out-Null
}
Import-Module IscsiTarget

if ($PSCmdlet.ShouldProcess($LunPath, 'Create folder')) {
    New-Item -Path $LunPath -ItemType Directory -Force | Out-Null
}

$luns = @(
    @{ File = 'Witness.vhdx'; Size = 1GB; Description = 'Cluster disk witness' },
    @{ File = 'Data01.vhdx'; Size = 100GB; Description = 'FS01 clustered data' }
)
foreach ($l in $luns) {
    $path = Join-Path -Path $LunPath -ChildPath $l.File
    if (-not (Get-IscsiVirtualDisk -Path $path -ErrorAction SilentlyContinue) -and
        $PSCmdlet.ShouldProcess($path, "Create $($l.Size / 1GB) GB dynamic iSCSI virtual disk")) {
        New-IscsiVirtualDisk -Path $path -SizeBytes $l.Size -Description $l.Description | Out-Null
    }
}

$ids = $InitiatorIqn | ForEach-Object { "IQN:$_" }
if (-not (Get-IscsiServerTarget -TargetName $TargetName -ErrorAction SilentlyContinue) -and
    $PSCmdlet.ShouldProcess($TargetName, "Create target for $($InitiatorIqn -join ', ')")) {
    New-IscsiServerTarget -TargetName $TargetName -InitiatorIds $ids | Out-Null
}
foreach ($l in $luns) {
    $path = Join-Path -Path $LunPath -ChildPath $l.File
    if ($PSCmdlet.ShouldProcess($path, "Map to $TargetName")) {
        Add-IscsiVirtualDiskTargetMapping -TargetName $TargetName -Path $path -ErrorAction SilentlyContinue
    }
}

if ($ChapCredential -and $PSCmdlet.ShouldProcess($TargetName, 'Enable CHAP')) {
    Set-IscsiServerTarget -TargetName $TargetName -EnableChap $true -Chap $ChapCredential
}

# Listen only on the storage networks
if ($PSCmdlet.ShouldProcess('iSCSI portal', "Restrict to $($PortalAddress -join ', ')")) {
    Get-IscsiTargetServerSetting | Select-Object -ExpandProperty Portals | ForEach-Object {
        $enable = $PortalAddress -contains $_.IPEndpoint.Address.ToString()
        Set-IscsiTargetServerSetting -IP $_.IPEndpoint.Address.ToString() -Enable $enable
    }
}

Get-IscsiServerTarget | Select-Object TargetName, Status, InitiatorIds, LunMappings | Format-List | Out-String | Write-Output
