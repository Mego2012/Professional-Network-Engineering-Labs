#Requires -Version 5.1
#Requires -Modules DFSR
<#
.SYNOPSIS
    Read-only DFSR evidence collector for lab 04-02-03 (run elevated on SRV-FS01, SRV-FS02 or CL01 with RSAT).

.DESCRIPTION
    - Backlog in both directions (Get-DfsrBacklog, count and first files).
    - Connections (Enabled), memberships (Enabled, ReadOnly, PrimaryMember, quotas), folder filters.
    - DFSR state per member from WMI (root\MicrosoftDFS DfsrReplicatedFolderInfo.State: 0 uninitialised, 1 initialised,
      2 initial sync, 3 auto recovery, 4 normal, 5 in error).
    - Counts of key DFS Replication events per member in the last -Hours: 2212/2213/2214 (dirty shutdown/recovery),
      4012 (content freshness), 4102/4104 (initial sync), 4114/4614/4604 (disable/initial/ok after resync),
      4202/4204 (staging), 4412 (conflict), 5002/5008/5014 (connection problems).
    - Files under the content path carrying the Temporary attribute.
    - Number of entries in the ConflictAndDeleted manifest (Get-DfsrPreservedFiles).

.PARAMETER Members
    Default SRV-FS01, SRV-FS02.

.PARAMETER Hours
    Event window (default 24).

.EXAMPLE
    .\Get-DfsrHuntEvidence.ps1 -Hours 4

.NOTES
    Lab: win-lab-04-02-03-dfsr-backlog-recovery. Static review only - not executed on an emulator.
#>
[CmdletBinding()]
param(
    [string[]]$Members = @('SRV-FS01', 'SRV-FS02'),
    [ValidateRange(1, 720)] [int]$Hours = 24
)

$group = 'RG-Hunt'; $folder = 'Data'

Write-Output '== Backlog'
foreach ($pair in @(@($Members[0], $Members[1]), @($Members[1], $Members[0]))) {
    $b = @(Get-DfsrBacklog -GroupName $group -FolderName $folder -SourceComputerName $pair[0] -DestinationComputerName $pair[1] -ErrorAction SilentlyContinue)
    Write-Output ("{0} -> {1}: {2} file(s) {3}" -f $pair[0], $pair[1], $b.Count, (($b | Select-Object -First 5 -ExpandProperty FileName) -join ', '))
}

Write-Output '== Configuration'
Get-DfsrConnection -GroupName $group | Format-Table SourceComputerName, DestinationComputerName, Enabled -AutoSize
Get-DfsrMembership -GroupName $group | Format-Table ComputerName, Enabled, ReadOnly, PrimaryMember, StagingPathQuotaInMB, ConflictAndDeletedQuotaInMB -AutoSize
Get-DfsReplicatedFolder -GroupName $group | Format-List FolderName, FileNameToExclude, DirectoryNameToExclude

$ids = 2212, 2213, 2214, 4012, 4102, 4104, 4114, 4202, 4204, 4412, 4604, 4614, 5002, 5008, 5014
foreach ($m in $Members) {
    Write-Output "== $m"
    Get-CimInstance -ComputerName $m -Namespace 'root\MicrosoftDFS' -ClassName DfsrReplicatedFolderInfo -ErrorAction SilentlyContinue |
        Format-Table ReplicationGroupName, ReplicatedFolderName, State -AutoSize
    Get-WinEvent -ComputerName $m -FilterHashtable @{ LogName = 'DFS Replication'; Id = $ids; StartTime = (Get-Date).AddHours(-$Hours) } -ErrorAction SilentlyContinue |
        Group-Object Id | Sort-Object Name | Format-Table @{ n = 'EventId'; e = { $_.Name } }, Count -AutoSize
    Invoke-Command -ComputerName $m -ScriptBlock {
        $temp = @(Get-ChildItem -Path 'E:\Data' -Recurse -File -Force -ErrorAction SilentlyContinue |
            Where-Object { $_.FullName -notlike '*\DfsrPrivate\*' -and ($_.Attributes -band [System.IO.FileAttributes]::Temporary) })
        "Files with Temporary attribute: $($temp.Count) $(($temp | Select-Object -First 5 -ExpandProperty Name) -join ', ')"
        $manifest = 'E:\Data\DfsrPrivate\ConflictAndDeletedManifest.xml'
        if (Test-Path $manifest) { "ConflictAndDeleted entries: $(@(Get-DfsrPreservedFiles -Path $manifest).Count)" }
    }
}
