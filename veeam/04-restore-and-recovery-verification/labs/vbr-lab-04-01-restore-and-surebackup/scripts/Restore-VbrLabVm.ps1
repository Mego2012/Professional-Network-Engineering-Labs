<#
.SYNOPSIS
    Lists restore points of a VM and performs an entire VM restore to the original location.

.DESCRIPTION
    Implements Task 3 of lab vbr-lab-04-01-restore-and-surebackup. Run on VBR01.
      1. Finds the backup (default BJ-HV-AAP) and the restore points of the VM (default APP01).
      2. Shows the newest -Show restore points.
      3. Selects the newest point, or the newest point created before -Before.
      4. Starts an entire VM restore to the ORIGINAL location with a mandatory reason that is
         written to the session history (audit trail). The current VM is overwritten, hence
         ConfirmImpact High: use -WhatIf first.
    Restores to a new location, Instant Recovery and file/item restores are done in the console
    in this lab (see README) because their parameters differ per platform and version.

.PARAMETER BackupName
    Backup (job) name (default BJ-HV-AAP).

.PARAMETER VMName
    Machine to restore (default APP01).

.PARAMETER Before
    Use the newest restore point created before this date/time.

.PARAMETER Reason
    Change/incident reference, stored with the restore session.

.PARAMETER Show
    Number of restore points to list (default 5).

.EXAMPLE
    .\Restore-VbrLabVm.ps1 -Reason 'LAB-INC-01 failed update on APP01' -WhatIf

.EXAMPLE
    .\Restore-VbrLabVm.ps1 -Before '2026-12-03 23:00' -Reason 'LAB-INC-02' -Confirm

.NOTES
    Lab: vbr-lab-04-01-restore-and-surebackup. Validation status: static review.
    Veeam PowerShell reference: https://helpcenter.veeam.com/docs/vbr/powershell/
    Cmdlets used: Connect-VBRServer, Get-VBRBackup, Get-VBRRestorePoint, Start-VBRRestoreVM,
    Disconnect-VBRServer. Check the Start-VBRRestoreVM parameter sets for your version before
    adapting it for alternate-location restores.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [string]$BackupName = 'BJ-HV-AAP',

    [string]$VMName = 'APP01',

    [datetime]$Before,

    [Parameter(Mandatory)]
    [ValidateLength(5, 200)]
    [string]$Reason,

    [ValidateRange(1, 50)]
    [int]$Show = 5
)

$ErrorActionPreference = 'Stop'
Import-Module Veeam.Backup.PowerShell
Connect-VBRServer -Server localhost -Credential (Get-Credential -Message 'Veeam console account (Restore Operator or higher)')
try {
    $backup = Get-VBRBackup -Name $BackupName
    if (-not $backup) { throw "Backup '$BackupName' not found." }

    $points = Get-VBRRestorePoint -Backup $backup -Name $VMName | Sort-Object CreationTime -Descending
    if (-not $points) { throw "No restore points for $VMName in $BackupName." }
    $points | Select-Object -First $Show Name, CreationTime, Type | Format-Table -AutoSize | Out-Host

    $rp = if ($PSBoundParameters.ContainsKey('Before')) {
        $points | Where-Object { $_.CreationTime -lt $Before } | Select-Object -First 1
    }
    else {
        $points | Select-Object -First 1
    }
    if (-not $rp) { throw "No restore point of $VMName older than $Before." }

    if ($PSCmdlet.ShouldProcess("$VMName (overwrite at original location)", "Restore from point $($rp.CreationTime)")) {
        $session = Start-VBRRestoreVM -RestorePoint $rp -Reason $Reason
        $session | Select-Object Name, Result, CreationTime, EndTime | Format-List
    }
}
finally {
    Disconnect-VBRServer
}
