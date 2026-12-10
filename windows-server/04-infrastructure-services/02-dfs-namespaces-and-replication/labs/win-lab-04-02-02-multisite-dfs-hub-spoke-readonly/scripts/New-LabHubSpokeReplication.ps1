#Requires -Version 5.1
#Requires -RunAsAdministrator
#Requires -Modules DFSR
<#
.SYNOPSIS
    Hub-and-spoke DFS Replication with a bandwidth schedule, filters and a read-only branch replica (lab 04-02-02).

.DESCRIPTION
    Run on SRV-FS01 (hub). Creates E:\Projects and E:\Policies shares on the members that host them, then
    replication group RG-Branches with folders Projects (SRV-FS01, SRV-BR1-FS) and Policies (all three servers):
      - connections only hub <-> spoke (no BR1 <-> BR2),
      - SRV-FS01 primary member, SRV-BR2-FS read-only for Policies and not a member of Projects,
      - file filter '~*, *.bak, *.tmp, *.pst' and directory filter 'Scratch',
      - Monday-Friday 08:00-18:00 throttled to -BusinessHoursLevel, full bandwidth otherwise,
      - Update-DfsrConfigurationFromAD on all members.
    Honours -WhatIf.

.PARAMETER Hub
    Hub server (default SRV-FS01).

.PARAMETER Branch1
    Branch server hosting Projects and Policies (default SRV-BR1-FS).

.PARAMETER Branch2
    Depot server with the read-only Policies replica (default SRV-BR2-FS).

.PARAMETER BusinessHoursLevel
    One hexadecimal bandwidth level (0-f) for business hours; 0 stops replication, f is full. See the help of
    Set-DfsrGroupSchedule for the level-to-rate table (default 6).

.EXAMPLE
    .\New-LabHubSpokeReplication.ps1 -WhatIf

.NOTES
    Lab: win-lab-04-02-02-multisite-dfs-hub-spoke-readonly. Static review only - not executed on an emulator.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$Hub = 'SRV-FS01',
    [string]$Branch1 = 'SRV-BR1-FS',
    [string]$Branch2 = 'SRV-BR2-FS',
    [ValidatePattern('^[0-9a-fA-F]$')]
    [string]$BusinessHoursLevel = '6'
)

$ErrorActionPreference = 'Stop'
$group = 'RG-Branches'
$spokes = $Branch1, $Branch2
$all = @($Hub) + $spokes
$hosting = @{ 'Projects' = @($Hub, $Branch1); 'Policies' = $all }

# 1. Content folders and shares ------------------------------------------------------------
foreach ($f in $hosting.Keys) {
    foreach ($srv in $hosting[$f]) {
        if ($PSCmdlet.ShouldProcess("\\$srv\$f", 'Create folder and share')) {
            Invoke-Command -ComputerName $srv -ArgumentList $f -ScriptBlock {
                param($Name)
                New-Item -Path "E:\$Name" -ItemType Directory -Force | Out-Null
                if (-not (Get-SmbShare -Name $Name -ErrorAction SilentlyContinue)) {
                    New-SmbShare -Name $Name -Path "E:\$Name" -ChangeAccess 'NT AUTHORITY\Authenticated Users' -FullAccess 'BUILTIN\Administrators' | Out-Null
                }
            }
        }
    }
}

# 2. Group, folders, members, connections --------------------------------------------------
if (-not (Get-DfsReplicationGroup -GroupName $group -ErrorAction SilentlyContinue) -and $PSCmdlet.ShouldProcess($group, 'Create replication group')) {
    New-DfsReplicationGroup -GroupName $group -Description 'Lab 04-02-02 hub and spoke' | Out-Null
    foreach ($f in $hosting.Keys) { New-DfsReplicatedFolder -GroupName $group -FolderName $f | Out-Null }
    Add-DfsrMember -GroupName $group -ComputerName $all | Out-Null
    foreach ($s in $spokes) { Add-DfsrConnection -GroupName $group -SourceComputerName $Hub -DestinationComputerName $s | Out-Null }
}

# 3. Memberships ---------------------------------------------------------------------------
if ($PSCmdlet.ShouldProcess($group, 'Set memberships (primary, read-only, staging)')) {
    foreach ($f in $hosting.Keys) {
        Set-DfsrMembership -GroupName $group -FolderName $f -ComputerName $Hub -ContentPath "E:\$f" -PrimaryMember $true `
            -StagingPathQuotaInMB 4096 -Force | Out-Null
    }
    Set-DfsrMembership -GroupName $group -FolderName 'Projects' -ComputerName $Branch1 -ContentPath 'E:\Projects' -StagingPathQuotaInMB 4096 -Force | Out-Null
    Set-DfsrMembership -GroupName $group -FolderName 'Policies' -ComputerName $Branch1 -ContentPath 'E:\Policies' -StagingPathQuotaInMB 4096 -Force | Out-Null
    Set-DfsrMembership -GroupName $group -FolderName 'Policies' -ComputerName $Branch2 -ContentPath 'E:\Policies' -ReadOnly $true `
        -StagingPathQuotaInMB 4096 -Force | Out-Null
    Set-DfsrMembership -GroupName $group -FolderName 'Projects' -ComputerName $Branch2 -DisableMembership $true -Force | Out-Null
}

# 4. Filters -------------------------------------------------------------------------------
if ($PSCmdlet.ShouldProcess($group, 'Set file and directory filters')) {
    foreach ($f in $hosting.Keys) {
        Set-DfsReplicatedFolder -GroupName $group -FolderName $f -FileNameToExclude '~*, *.bak, *.tmp, *.pst' -DirectoryNameToExclude 'Scratch' | Out-Null
    }
}

# 5. Schedule: 96 quarter-hours per day ----------------------------------------------------
$business = ('f' * 32) + ($BusinessHoursLevel * 40) + ('f' * 24)
if ($PSCmdlet.ShouldProcess($group, "Weekday schedule, level $BusinessHoursLevel from 08:00 to 18:00")) {
    Set-DfsrGroupSchedule -GroupName $group -Day Monday, Tuesday, Wednesday, Thursday, Friday -BandwidthDetail $business | Out-Null
}

# 6. Poll AD -------------------------------------------------------------------------------
if ($PSCmdlet.ShouldProcess(($all -join ', '), 'Update-DfsrConfigurationFromAD')) { Update-DfsrConfigurationFromAD -ComputerName $all }

Get-DfsrMembership -GroupName $group | Format-Table FolderName, ComputerName, ContentPath, PrimaryMember, ReadOnly, Enabled -AutoSize
Get-DfsrConnection -GroupName $group | Format-Table SourceComputerName, DestinationComputerName, Enabled -AutoSize
