<#
.SYNOPSIS
    Reports every Veeam replica with its newest restore point and flags replicas that violate the RPO.

.DESCRIPTION
    Implements Task 4 and the runbook "pre-failover check" of lab vbr-lab-05-01-hyperv-replication-failover.
    Run on the DR backup server VBRDR01. Read-only:
      - For each replica (Get-VBRReplica) lists the job, the newest restore point and its age.
      - Marks RpoMet = False when the newest point is older than -RpoMinutes.
      - Lists the last sessions of replication jobs (names starting with -JobPrefix).
      - Lists failover plans if the Get-VBRFailoverPlan cmdlet exists in the installed module version.

.PARAMETER RpoMinutes
    RPO target in minutes (default 60).

.PARAMETER JobPrefix
    Prefix of replication job names (default RJ-).

.EXAMPLE
    .\Get-VbrReplicaStatus.ps1 -RpoMinutes 30 | Format-Table -AutoSize

.NOTES
    Lab: vbr-lab-05-01-hyperv-replication-failover. Validation status: static review.
    Veeam PowerShell reference: https://helpcenter.veeam.com/docs/vbr/powershell/
    Cmdlets used: Connect-VBRServer, Get-VBRReplica, Get-VBRRestorePoint, Get-VBRBackupSession,
    Get-VBRFailoverPlan (optional), Disconnect-VBRServer.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateRange(1, 10080)]
    [int]$RpoMinutes = 60,

    [string]$JobPrefix = 'RJ-'
)

$ErrorActionPreference = 'Stop'
Import-Module Veeam.Backup.PowerShell
Connect-VBRServer -Server localhost -Credential (Get-Credential -Message 'Veeam console account')
try {
    $now = Get-Date
    foreach ($replica in Get-VBRReplica) {
        $points = Get-VBRRestorePoint -Backup $replica | Sort-Object CreationTime -Descending
        foreach ($vm in ($points | Group-Object Name)) {
            $newest = $vm.Group | Select-Object -First 1
            $age = [int]($now - $newest.CreationTime).TotalMinutes
            [pscustomobject]@{
                Job          = $replica.JobName
                VM           = $vm.Name
                Points       = $vm.Count
                NewestPoint  = $newest.CreationTime
                AgeMinutes   = $age
                RpoMet       = $age -le $RpoMinutes
            }
        }
    }

    Write-Verbose 'Recent replication sessions:'
    Get-VBRBackupSession |
        Where-Object { $_.JobName -like "$JobPrefix*" } |
        Sort-Object CreationTime -Descending |
        Select-Object -First 5 |
        ForEach-Object { Write-Verbose ("  {0} {1} {2}" -f $_.JobName, $_.Result, $_.CreationTime) }

    if (Get-Command -Name Get-VBRFailoverPlan -ErrorAction SilentlyContinue) {
        Get-VBRFailoverPlan | ForEach-Object { Write-Verbose ("Failover plan: {0}" -f $_.Name) }
    }
}
finally {
    Disconnect-VBRServer
}
