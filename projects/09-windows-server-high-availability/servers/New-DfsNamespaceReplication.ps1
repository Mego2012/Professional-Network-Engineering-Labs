<#
.SYNOPSIS
    Creates the domain-based namespace \\corp.example.com\Files and replicates the
    Projects folder between HQ (clustered FS01) and BR1 (BR1-FS01) with DFSR
    (project 09-windows-server-high-availability).

.DESCRIPTION
    Namespace (Windows Server 2008 mode, access-based enumeration, site costing):
        Root  \\corp.example.com\Files    namespace servers DC01 (HQ) and DC03 (BR1)
        Link  Projects -> \\FS01\Projects       (HQ, clustered)
                       -> \\BR1-FS01\Projects   (BR1)
        Clients receive the target in their own AD site first (lowest site-link cost next).
    Replication group RG-Projects:
        members FS01 (clustered file server role - DFSR runs on both nodes) and BR1-FS01
        FS01 is the primary member for the initial sync (its content wins once).
        Staging quota 16 GB; bandwidth schedule: full speed 19:00-07:00, 32 Mb/s by day.

    DFSR is multi-master with last-writer-wins; it suits branch read/write of
    different files, not concurrent editing of the same file (README section 9).

    Static review only - not executed on an emulator.

.EXAMPLE
    .\New-DfsNamespaceReplication.ps1 -WhatIf
#>
#Requires -Version 5.1
#Requires -Modules DFSN, DFSR
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
param(
    [ValidateNotNullOrEmpty()][string]$Domain = 'corp.example.com',
    [ValidateNotNullOrEmpty()][string[]]$NamespaceServer = @('DC01', 'DC03'),
    [ValidateNotNullOrEmpty()][string]$HubMember = 'FS01',
    [ValidateNotNullOrEmpty()][string]$BranchMember = 'BR1-FS01',
    [ValidateNotNullOrEmpty()][string]$HubPath = 'E:\Shares\Projects',
    [ValidateNotNullOrEmpty()][string]$BranchPath = 'D:\Shares\Projects',
    [ValidateRange(1024, 1048576)][int]$StagingQuotaMB = 16384
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$root = "\\$Domain\Files"

# 1. Namespace root share on each namespace server
foreach ($s in $NamespaceServer) {
    if ($PSCmdlet.ShouldProcess($s, 'Install FS-DFS-Namespace and create root share Files')) {
        Invoke-Command -ComputerName $s -ScriptBlock {
            Install-WindowsFeature -Name FS-DFS-Namespace -IncludeManagementTools | Out-Null
            New-Item -Path 'C:\DFSRoots\Files' -ItemType Directory -Force | Out-Null
            if (-not (Get-SmbShare -Name 'Files' -ErrorAction SilentlyContinue)) {
                New-SmbShare -Name 'Files' -Path 'C:\DFSRoots\Files' -ReadAccess 'Everyone' | Out-Null
            }
        }
    }
}

if (-not (Get-DfsnRoot -Path $root -ErrorAction SilentlyContinue) -and
    $PSCmdlet.ShouldProcess($root, 'Create domain-based namespace (2008 mode)')) {
    New-DfsnRoot -Path $root -TargetPath "\\$($NamespaceServer[0])\Files" -Type DomainV2 -EnableSiteCosting $true -EnableAccessBasedEnumeration $true | Out-Null
}
foreach ($s in $NamespaceServer | Select-Object -Skip 1) {
    if (-not (Get-DfsnRootTarget -Path $root | Where-Object { $_.TargetPath -eq "\\$s\Files" }) -and
        $PSCmdlet.ShouldProcess($root, "Add root target \\$s\Files")) {
        New-DfsnRootTarget -Path $root -TargetPath "\\$s\Files" | Out-Null
    }
}

$folder = "$root\Projects"
if (-not (Get-DfsnFolder -Path $folder -ErrorAction SilentlyContinue) -and
    $PSCmdlet.ShouldProcess($folder, "Create folder with target \\$HubMember\Projects")) {
    New-DfsnFolder -Path $folder -TargetPath "\\$HubMember\Projects" -EnableTargetFailback $true | Out-Null
}
if (-not (Get-DfsnFolderTarget -Path $folder | Where-Object { $_.TargetPath -eq "\\$BranchMember\Projects" }) -and
    $PSCmdlet.ShouldProcess($folder, "Add target \\$BranchMember\Projects")) {
    New-DfsnFolderTarget -Path $folder -TargetPath "\\$BranchMember\Projects" | Out-Null
}

# 2. Replication
$rg = 'RG-Projects'
if (-not (Get-DfsReplicationGroup -GroupName $rg -ErrorAction SilentlyContinue) -and
    $PSCmdlet.ShouldProcess($rg, "Create replication group ($HubMember <-> $BranchMember)")) {
    New-DfsReplicationGroup -GroupName $rg -DomainName $Domain | Out-Null
    New-DfsReplicatedFolder -GroupName $rg -FolderName 'Projects' -DfsnPath $folder | Out-Null
    Add-DfsrMember -GroupName $rg -ComputerName $HubMember, $BranchMember | Out-Null
    Add-DfsrConnection -GroupName $rg -SourceComputerName $HubMember -DestinationComputerName $BranchMember | Out-Null
}
if ($PSCmdlet.ShouldProcess($rg, 'Set memberships, primary member and staging quota')) {
    Set-DfsrMembership -GroupName $rg -FolderName 'Projects' -ComputerName $HubMember -ContentPath $HubPath `
        -PrimaryMember $true -StagingPathQuotaInMB $StagingQuotaMB -Force | Out-Null
    Set-DfsrMembership -GroupName $rg -FolderName 'Projects' -ComputerName $BranchMember -ContentPath $BranchPath `
        -StagingPathQuotaInMB $StagingQuotaMB -Force | Out-Null
}

# Bandwidth: 32 Mb/s 07:00-19:00 Mon-Fri, full outside business hours.
# 96 hex digits per day, one per quarter-hour from 00:00. Digit values: 0 = no replication,
# 1 = 16 Kb/s ... 9 = 8 Mb/s, a = 16 Mb/s, b = 32 Mb/s, c = 64 Mb/s ... f = full bandwidth.
$business = ('f' * 28) + ('b' * 48) + ('f' * 20)
$weekend = 'f' * 96
if ($PSCmdlet.ShouldProcess($rg, 'Apply bandwidth schedule')) {
    foreach ($day in 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday') {
        Set-DfsrGroupSchedule -GroupName $rg -Day $day -BandwidthDetail $business | Out-Null
    }
    foreach ($day in 'Saturday', 'Sunday') {
        Set-DfsrGroupSchedule -GroupName $rg -Day $day -BandwidthDetail $weekend | Out-Null
    }
}

Write-Output 'Poll AD on members: Update-DfsrConfigurationFromAD -ComputerName FS01, BR1-FS01'
Write-Output 'Check backlog: Get-DfsrBacklog -GroupName RG-Projects -FolderName Projects -SourceComputerName FS01 -DestinationComputerName BR1-FS01'
