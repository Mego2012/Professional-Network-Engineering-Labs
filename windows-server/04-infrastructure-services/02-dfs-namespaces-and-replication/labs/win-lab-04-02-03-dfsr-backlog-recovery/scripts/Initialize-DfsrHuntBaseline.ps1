#Requires -Version 5.1
#Requires -RunAsAdministrator
#Requires -Modules DFSR
<#
.SYNOPSIS
    Builds replication group RG-Hunt (E:\Data, SRV-FS01 primary, SRV-FS02) for lab 04-02-03. Run on SRV-FS01.

.DESCRIPTION
    Installs DFS Replication on both members (remotely), creates E:\Data and share Data, the group, folder, two-way
    connection, memberships (staging 4 GB, conflict quota 1 GB, default filter '~*, *.bak, *.tmp') and polls AD.
    Seeds sample files on SRV-FS01. Honours -WhatIf.

.PARAMETER Members
    Default SRV-FS01, SRV-FS02 (first one becomes primary).

.EXAMPLE
    .\Initialize-DfsrHuntBaseline.ps1 -WhatIf

.NOTES
    Lab: win-lab-04-02-03-dfsr-backlog-recovery. Static review only - not executed on an emulator.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string[]]$Members = @('SRV-FS01', 'SRV-FS02')
)

$ErrorActionPreference = 'Stop'
$group = 'RG-Hunt'

foreach ($m in $Members) {
    if ($PSCmdlet.ShouldProcess($m, 'Install FS-DFS-Replication, create E:\Data and share Data')) {
        Invoke-Command -ComputerName $m -ScriptBlock {
            Install-WindowsFeature -Name FS-DFS-Replication -IncludeManagementTools | Out-Null
            New-Item -Path 'E:\Data' -ItemType Directory -Force | Out-Null
            if (-not (Get-SmbShare -Name 'Data' -ErrorAction SilentlyContinue)) {
                New-SmbShare -Name 'Data' -Path 'E:\Data' -ChangeAccess 'NT AUTHORITY\Authenticated Users' -FullAccess 'BUILTIN\Administrators' | Out-Null
            }
        }
    }
}

if ($PSCmdlet.ShouldProcess('E:\Data on ' + $Members[0], 'Seed sample files')) {
    1..50 | ForEach-Object { Set-Content -Path ("E:\Data\doc{0:D3}.txt" -f $_) -Value "Lab document $_" }
    New-Item -Path 'E:\Data\Finance' -ItemType Directory -Force | Out-Null
    Set-Content -Path 'E:\Data\Finance\budget.txt' -Value 'Budget v1'
}

if (-not (Get-DfsReplicationGroup -GroupName $group -ErrorAction SilentlyContinue) -and $PSCmdlet.ShouldProcess($group, 'Create group, folder, members, connection')) {
    New-DfsReplicationGroup -GroupName $group | Out-Null
    New-DfsReplicatedFolder -GroupName $group -FolderName 'Data' -FileNameToExclude '~*, *.bak, *.tmp' | Out-Null
    Add-DfsrMember -GroupName $group -ComputerName $Members | Out-Null
    Add-DfsrConnection -GroupName $group -SourceComputerName $Members[0] -DestinationComputerName $Members[1] | Out-Null
}
if ($PSCmdlet.ShouldProcess($group, 'Set memberships')) {
    Set-DfsrMembership -GroupName $group -FolderName 'Data' -ComputerName $Members[0] -ContentPath 'E:\Data' -PrimaryMember $true `
        -StagingPathQuotaInMB 4096 -ConflictAndDeletedQuotaInMB 1024 -Force | Out-Null
    Set-DfsrMembership -GroupName $group -FolderName 'Data' -ComputerName $Members[1] -ContentPath 'E:\Data' `
        -StagingPathQuotaInMB 4096 -ConflictAndDeletedQuotaInMB 1024 -Force | Out-Null
    Update-DfsrConfigurationFromAD -ComputerName $Members
}
Write-Output 'Wait for event 4104 on SRV-FS02 (initial sync finished), then checkpoint all VMs as baseline.'
