<#
.SYNOPSIS
    Encrypts the backup volume with BitLocker, escrows the recovery password to AD DS, and can
    recover (unlock) the volume from the escrowed password.

.DESCRIPTION
    -Mode Enable  : checks the BitLocker feature, adds a recovery password protector, starts
                    XTS-AES 256 used-space-only encryption, and backs the recovery password up
                    to the computer object in AD DS (Backup-BitLockerKeyProtector). The recovery
                    password is never printed.
    -Mode Status  : shows Get-BitLockerVolume details and whether a recovery object exists in AD.
    -Mode Recover : reads the newest msFVE-RecoveryPassword for this computer from AD DS and unlocks
                    the locked volume with it, without displaying the password.
    Requires the BitLocker feature (Install-WindowsFeature BitLocker -IncludeAllSubFeature
    -IncludeManagementTools, restart). Supports -WhatIf and -Confirm.

.PARAMETER MountPoint
    Volume to protect. Default: E:.

.PARAMETER Mode
    Enable, Status or Recover.

.EXAMPLE
    .\Enable-LabBackupVolumeEncryption.ps1 -Mode Enable -WhatIf

.EXAMPLE
    .\Enable-LabBackupVolumeEncryption.ps1 -Mode Recover

.NOTES
    Lab: win-lab-05-05-02-ad-snapshots-gpo-and-bitlocker-recovery. Run elevated on DC02. Reading the
    recovery password requires rights on msFVE-RecoveryInformation (Domain Admins by default).
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [Parameter()]
    [ValidatePattern('^[D-Zd-z]:$')]
    [string]$MountPoint = 'E:',

    [Parameter(Mandatory)]
    [ValidateSet('Enable', 'Status', 'Recover')]
    [string]$Mode
)

Import-Module -Name BitLocker, ActiveDirectory -ErrorAction Stop

function Get-EscrowedRecoveryObject {
    $computer = Get-ADComputer -Identity $env:COMPUTERNAME
    Get-ADObject -SearchBase $computer.DistinguishedName -Filter 'objectClass -eq "msFVE-RecoveryInformation"' `
        -Properties 'msFVE-RecoveryPassword', 'msFVE-RecoveryGuid', whenCreated | Sort-Object -Property whenCreated
}

try {
    switch ($Mode) {
        'Status' {
            Get-BitLockerVolume -MountPoint $MountPoint |
                Select-Object -Property MountPoint, VolumeStatus, ProtectionStatus, LockStatus, EncryptionMethod, EncryptionPercentage,
                @{ n = 'Protectors'; e = { $_.KeyProtector.KeyProtectorType -join ', ' } }
            Get-EscrowedRecoveryObject | Select-Object -Property Name, whenCreated
        }
        'Enable' {
            if ((Get-WindowsFeature -Name BitLocker).InstallState -ne 'Installed') {
                throw 'BitLocker feature not installed: Install-WindowsFeature BitLocker -IncludeAllSubFeature -IncludeManagementTools -Restart'
            }
            if ($PSCmdlet.ShouldProcess($MountPoint, 'Enable BitLocker (XTS-AES 256, used space only, recovery password)')) {
                Enable-BitLocker -MountPoint $MountPoint -EncryptionMethod XtsAes256 -UsedSpaceOnly -RecoveryPasswordProtector -ErrorAction Stop | Out-Null
            }
            $volume = Get-BitLockerVolume -MountPoint $MountPoint
            $protector = $volume.KeyProtector | Where-Object KeyProtectorType -EQ 'RecoveryPassword' | Select-Object -Last 1
            if ($protector -and $PSCmdlet.ShouldProcess($MountPoint, "Escrow recovery password $($protector.KeyProtectorId) to AD DS")) {
                Backup-BitLockerKeyProtector -MountPoint $MountPoint -KeyProtectorId $protector.KeyProtectorId -ErrorAction Stop | Out-Null
            }
            if ($PSCmdlet.ShouldProcess($MountPoint, 'Enable auto-unlock (requires an encrypted OS volume; skipped otherwise)')) {
                $os = Get-BitLockerVolume -MountPoint $env:SystemDrive
                if ($os.ProtectionStatus -eq 'On') { Enable-BitLockerAutoUnlock -MountPoint $MountPoint | Out-Null }
                else { Write-Warning -Message 'OS volume not protected: the data volume must be unlocked manually after each restart.' }
            }
        }
        'Recover' {
            $volume = Get-BitLockerVolume -MountPoint $MountPoint
            if ($volume.LockStatus -ne 'Locked') { Write-Output "$MountPoint is not locked."; return }
            $ids = @($volume.KeyProtector | Where-Object KeyProtectorType -EQ 'RecoveryPassword' | ForEach-Object { $_.KeyProtectorId.Trim('{', '}') })
            $record = Get-EscrowedRecoveryObject | Where-Object { $ids -contains ([guid]$_.'msFVE-RecoveryGuid').Guid } | Select-Object -Last 1
            if (-not $record) { throw 'No escrowed recovery password in AD DS matches a protector on this volume.' }
            if ($PSCmdlet.ShouldProcess($MountPoint, 'Unlock with the recovery password escrowed in AD DS')) {
                Unlock-BitLocker -MountPoint $MountPoint -RecoveryPassword $record.'msFVE-RecoveryPassword' -ErrorAction Stop | Out-Null
                Write-Output "$MountPoint unlocked with recovery object $($record.Name). Rotate the recovery password now."
            }
        }
    }
}
catch {
    Write-Error -Message "BitLocker action '$Mode' failed: $($_.Exception.Message)"
    exit 1
}
