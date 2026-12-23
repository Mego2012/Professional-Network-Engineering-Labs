<#
.SYNOPSIS
    Read-only evidence for BitLocker managed by Kaspersky Endpoint Security Full Disk Encryption:
    TPM state, volume encryption status, key protector TYPES and IDs (never the recovery password),
    BitLocker Group Policy values that may conflict with the KES policy, and recent BitLocker events.

.DESCRIPTION
    Run elevated on the client. The script deliberately never prints recovery passwords: it shows
    only the protector type and KeyProtectorId, which is what the administrator needs to look up
    the matching recovery key in Kaspersky Security Center.
    Sections:
      * TPM      - Get-Tpm (present, ready, enabled, activated)
      * Volume   - Get-BitLockerVolume for the system drive (status, percentage, method, protection)
      * Policy   - values under HKLM:\SOFTWARE\Policies\Microsoft\FVE (set by GPO); any values here
                   come from a Group Policy and can conflict with the KES encryption policy
      * Events   - last 15 events of Microsoft-Windows-BitLocker/BitLocker Management

.EXAMPLE
    .\Get-KesEncryptionEvidence.ps1 | Format-List

.NOTES
    Lab: ksc-lab-04-03-encryption-and-detection-response. Validation status: static review.
#>
[CmdletBinding()]
param(
    [string]$MountPoint = $env:SystemDrive
)

#Requires -RunAsAdministrator
$ErrorActionPreference = 'Stop'

$tpm = Get-Tpm -ErrorAction SilentlyContinue
$vol = Get-BitLockerVolume -MountPoint $MountPoint -ErrorAction SilentlyContinue
$protectors = if ($vol) {
    ($vol.KeyProtector | ForEach-Object { '{0} {1}' -f $_.KeyProtectorType, $_.KeyProtectorId }) -join '; '
}

$fve = Get-ItemProperty -Path 'HKLM:\SOFTWARE\Policies\Microsoft\FVE' -ErrorAction SilentlyContinue
$gpoValues = if ($fve) {
    ($fve.PSObject.Properties | Where-Object { $_.Name -notlike 'PS*' } | ForEach-Object { '{0}={1}' -f $_.Name, $_.Value }) -join '; '
}

$events = Get-WinEvent -LogName 'Microsoft-Windows-BitLocker/BitLocker Management' -MaxEvents 15 -ErrorAction SilentlyContinue |
    ForEach-Object { '{0:yyyy-MM-dd HH:mm} [{1}] {2}' -f $_.TimeCreated, $_.Id, ($_.Message -split "`r?`n")[0] }

[pscustomobject]@{
    ComputerName      = $env:COMPUTERNAME
    TpmPresent        = if ($tpm) { $tpm.TpmPresent } else { $false }
    TpmReady          = if ($tpm) { $tpm.TpmReady } else { $false }
    VolumeStatus      = if ($vol) { $vol.VolumeStatus } else { 'n/a' }
    EncryptionPercent = if ($vol) { $vol.EncryptionPercentage } else { $null }
    EncryptionMethod  = if ($vol) { $vol.EncryptionMethod } else { $null }
    ProtectionStatus  = if ($vol) { $vol.ProtectionStatus } else { $null }
    KeyProtectors     = $protectors
    BitLockerGpo      = if ($gpoValues) { $gpoValues } else { 'none (no BitLocker GPO values)' }
    RecentEvents      = $events -join [Environment]::NewLine
}
