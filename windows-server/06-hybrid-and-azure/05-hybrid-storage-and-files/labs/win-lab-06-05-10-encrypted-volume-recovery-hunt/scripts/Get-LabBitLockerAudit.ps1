#Requires -Modules ActiveDirectory
<#
.SYNOPSIS
    Read-only BitLocker escrow and rotation audit for one or more servers (win-lab-06-05-10).
.DESCRIPTION
    For every BitLocker volume of each computer it lists the recovery-password protectors and checks:
      Escrowed   - an msFVE-RecoveryInformation object whose name contains the protector's Key ID exists in AD DS
      StaleInAD  - AD records whose Key ID no longer exists on any volume (candidates for clean-up after review)
      AgeDays    - age of the AD record (whenCreated), compared with -MaxAgeDays for the rotation policy; a password
                   that was used for a recovery must be rotated regardless of its age (the lab tracks that by hand)
    No recovery password is read or printed.
.EXAMPLE
    .\Get-LabBitLockerAudit.ps1 -ComputerName SRV-APP01, SRV-APP02 -MaxAgeDays 90
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string[]] $ComputerName,
    [int] $MaxAgeDays = 90
)

foreach ($c in $ComputerName) {
    $adComputer = Get-ADComputer -Identity $c
    $records = Get-ADObject -SearchBase $adComputer.DistinguishedName -Filter 'objectClass -eq "msFVE-RecoveryInformation"' -Properties whenCreated
    $volumes = Invoke-Command -ComputerName $c -ScriptBlock {
        Get-BitLockerVolume | ForEach-Object {
            $v = $_
            $v.KeyProtector | Where-Object KeyProtectorType -eq 'RecoveryPassword' | ForEach-Object {
                [pscustomobject]@{ MountPoint = $v.MountPoint; KeyId = $_.KeyProtectorId.Trim('{}'); Status = "$($v.VolumeStatus)/$($v.LockStatus)" }
            }
        }
    }
    $liveIds = @($volumes.KeyId)
    foreach ($v in $volumes) {
        $rec = $records | Where-Object { $_.Name -like "*{$($v.KeyId)}*" } | Select-Object -First 1
        [pscustomobject]@{
            Computer  = $c
            Volume    = $v.MountPoint
            KeyId     = $v.KeyId.Substring(0, 8)
            State     = $v.Status
            Escrowed  = [bool]$rec
            AgeDays   = if ($rec) { [int]((Get-Date) - $rec.whenCreated).TotalDays } else { $null }
            Finding   = if (-not $rec) { 'NOT ESCROWED' } elseif (((Get-Date) - $rec.whenCreated).TotalDays -gt $MaxAgeDays) { 'ROTATE (age)' } else { 'OK' }
        }
    }
    foreach ($r in $records) {
        $id = [regex]::Match($r.Name, '\{([0-9A-Fa-f-]{36})\}').Groups[1].Value
        if ($id -and $liveIds -notcontains $id) {
            [pscustomobject]@{ Computer = $c; Volume = '-'; KeyId = $id.Substring(0, 8); State = 'record only'; Escrowed = $true; AgeDays = [int]((Get-Date) - $r.whenCreated).TotalDays; Finding = 'STALE AD RECORD' }
        }
    }
}
