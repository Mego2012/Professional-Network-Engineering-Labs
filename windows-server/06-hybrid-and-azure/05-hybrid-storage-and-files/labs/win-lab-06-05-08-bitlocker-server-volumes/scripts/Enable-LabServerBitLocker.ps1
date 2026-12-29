#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Encrypts the OS and data volumes of SRV-APP01 and escrows the recovery passwords to AD DS (win-lab-06-05-08).
.DESCRIPTION
    Prerequisites: BitLocker feature installed (restart done), escrow GPO applied (gpupdate), vTPM present.
    1. OS volume: TPM protector + recovery password, XTS-AES 256, used space only; recovery password backed up to AD DS.
    2. Data volume: recovery password, XTS-AES 256, auto-unlock (requires the OS volume to be encrypted), backed up to AD DS.
    No recovery password is printed: read it from AD DS (BitLocker Recovery tab) when you need it.
    Supports -WhatIf.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string] $OsVolume = $env:SystemDrive,
    [string] $DataVolume = 'E:'
)
$ErrorActionPreference = 'Stop'

$tpm = Get-Tpm
if (-not ($tpm.TpmPresent -and $tpm.TpmReady)) { throw 'No ready TPM: enable the vTPM on the VM (Gen 2, Secure Boot, key protector).' }

function Backup-RecoveryPassword([string] $MountPoint) {
    $rp = (Get-BitLockerVolume -MountPoint $MountPoint).KeyProtector | Where-Object KeyProtectorType -eq 'RecoveryPassword'
    foreach ($p in $rp) { Backup-BitLockerKeyProtector -MountPoint $MountPoint -KeyProtectorId $p.KeyProtectorId | Out-Null }
}

$os = Get-BitLockerVolume -MountPoint $OsVolume
if ($os.VolumeStatus -eq 'FullyDecrypted' -and $PSCmdlet.ShouldProcess($OsVolume, 'Enable BitLocker (TPM + recovery password)')) {
    Add-BitLockerKeyProtector -MountPoint $OsVolume -RecoveryPasswordProtector | Out-Null
    Backup-RecoveryPassword $OsVolume
    Enable-BitLocker -MountPoint $OsVolume -EncryptionMethod XtsAes256 -UsedSpaceOnly -TpmProtector | Out-Null
}

$data = Get-BitLockerVolume -MountPoint $DataVolume
if ($data.VolumeStatus -eq 'FullyDecrypted' -and $PSCmdlet.ShouldProcess($DataVolume, 'Enable BitLocker (recovery password + auto-unlock)')) {
    Enable-BitLocker -MountPoint $DataVolume -EncryptionMethod XtsAes256 -UsedSpaceOnly -RecoveryPasswordProtector | Out-Null
    Backup-RecoveryPassword $DataVolume
    Enable-BitLockerAutoUnlock -MountPoint $DataVolume | Out-Null
}

Get-BitLockerVolume | Select-Object MountPoint, VolumeStatus, EncryptionMethod, ProtectionStatus,
    @{ n = 'Protectors'; e = { ($_.KeyProtector.KeyProtectorType) -join ', ' } }
