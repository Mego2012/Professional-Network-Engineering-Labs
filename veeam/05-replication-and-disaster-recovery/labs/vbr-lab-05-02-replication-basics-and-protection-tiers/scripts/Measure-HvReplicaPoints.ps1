<#
.SYNOPSIS
    Measures replica restore points on the target Hyper-V host: number of checkpoints per replica VM, age of the
    newest one (current replication RPO) and the intervals between them.

.DESCRIPTION
    Runs on the replica target host (HV03 in lab 05-02, HV02 in labs 05-01/05-03) with the Hyper-V PowerShell module.
    Veeam keeps Hyper-V replica restore points as checkpoints of the replica VM, so the checkpoint creation times are
    an independent, hypervisor-side record of when each replication cycle finished. Read-only; no Veeam cmdlets.

.PARAMETER VMName
    Replica VM names (default: every VM whose name ends with '_replica').

.PARAMETER RpoTargetMinutes
    The RPO target the newest point is compared with.

.EXAMPLE
    .\Measure-HvReplicaPoints.ps1 -RpoTargetMinutes 30

.NOTES
    Labs: vbr-lab-05-02-replication-basics-and-protection-tiers, vbr-lab-05-03-dr-drill-rpo-rto.
    Validation status: static review (not executed).
#>
[CmdletBinding()]
param(
    [string[]]$VMName,
    [ValidateRange(1, 10080)]
    [int]$RpoTargetMinutes = 30
)

$ErrorActionPreference = 'Stop'
Import-Module Hyper-V -ErrorAction Stop

$vms = if ($VMName) { Get-VM -Name $VMName } else { Get-VM | Where-Object Name -like '*_replica' }
if (-not $vms) { Write-Warning 'No replica VMs found'; return }

$now = Get-Date
foreach ($vm in $vms) {
    $points = @(Get-VMSnapshot -VM $vm | Sort-Object CreationTime)
    $intervals = @()
    for ($i = 1; $i -lt $points.Count; $i++) {
        $intervals += [math]::Round(($points[$i].CreationTime - $points[$i - 1].CreationTime).TotalMinutes, 1)
    }
    $newest = if ($points.Count) { $points[-1].CreationTime } else { $null }
    $age = if ($newest) { [math]::Round(($now - $newest).TotalMinutes, 1) } else { $null }
    [pscustomobject]@{
        ReplicaVM        = $vm.Name
        State            = $vm.State
        RestorePoints    = $points.Count
        Oldest           = if ($points.Count) { $points[0].CreationTime } else { $null }
        Newest           = $newest
        NewestAgeMinutes = $age
        RpoMet           = ($null -ne $age) -and ($age -le $RpoTargetMinutes)
        IntervalsMinutes = ($intervals -join ', ')
    }
}
