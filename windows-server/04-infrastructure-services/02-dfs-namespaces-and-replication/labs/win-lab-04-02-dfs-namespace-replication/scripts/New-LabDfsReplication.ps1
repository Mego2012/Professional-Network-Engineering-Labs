#Requires -Version 5.1
#Requires -RunAsAdministrator
#Requires -Modules DFSR
<#
.SYNOPSIS
    Creates replication group RG-Projects between two file servers.

.DESCRIPTION
    - Creates the content folder and an SMB share on each member (for the DFS namespace targets).
    - Calculates the staging quota from the 32 largest files on the primary member
      (x 1.5, minimum 4096 MB).
    - Creates the replication group, replicated folder, members, a bidirectional
      connection (full mesh for two members) and memberships with the primary flag.
    - Forces both members to poll AD.

.PARAMETER GroupName
    Replication group name. Default RG-Projects.

.PARAMETER FolderName
    Replicated folder name (also the share name). Default Projects.

.PARAMETER PrimaryMember
    Authoritative member for initial replication.

.PARAMETER Member
    Other members.

.PARAMETER ContentPath
    Local content path on every member.

.EXAMPLE
    .\New-LabDfsReplication.ps1 -PrimaryMember SRV-FS01 -Member SRV-FS02 -ContentPath 'E:\Projects' -WhatIf

.NOTES
    Lab: win-lab-04-02-dfs-namespace-replication. Static review only.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidatePattern('^[A-Za-z0-9-]+$')][string]$GroupName = 'RG-Projects',
    [ValidatePattern('^[A-Za-z0-9-]+$')][string]$FolderName = 'Projects',
    [Parameter(Mandatory)][ValidateNotNullOrEmpty()][string]$PrimaryMember,
    [Parameter(Mandatory)][ValidateCount(1, 9)][string[]]$Member,
    [Parameter(Mandatory)][ValidatePattern('^[A-Za-z]:\\')][string]$ContentPath
)

$ErrorActionPreference = 'Stop'
$allMembers = @($PrimaryMember) + $Member

# Content folder + share on each member
foreach ($m in $allMembers) {
    if ($PSCmdlet.ShouldProcess($m, "Create $ContentPath and share $FolderName")) {
        Invoke-Command -ComputerName $m -ScriptBlock {
            param($path, $share)
            New-Item -Path $path -ItemType Directory -Force | Out-Null
            if (-not (Get-SmbShare -Name $share -ErrorAction SilentlyContinue)) {
                New-SmbShare -Name $share -Path $path -FullAccess 'NT AUTHORITY\Authenticated Users' `
                    -FolderEnumerationMode AccessBased | Out-Null
            }
        } -ArgumentList $ContentPath, $FolderName
    }
}

# Staging quota: 32 largest files x 1.5, minimum 4 GB
$largestBytes = Invoke-Command -ComputerName $PrimaryMember -ScriptBlock {
    param($path)
    (Get-ChildItem -Path $path -Recurse -File -ErrorAction SilentlyContinue |
        Sort-Object -Property Length -Descending | Select-Object -First 32 |
        Measure-Object -Property Length -Sum).Sum
} -ArgumentList $ContentPath
$stagingMB = [math]::Max(4096, [math]::Ceiling(($largestBytes / 1MB) * 1.5))
Write-Verbose ("32 largest files: {0:N0} MB -> staging quota {1} MB" -f ($largestBytes / 1MB), $stagingMB)

if (-not (Get-DfsReplicationGroup -GroupName $GroupName -ErrorAction SilentlyContinue)) {
    if ($PSCmdlet.ShouldProcess($GroupName, 'Create replication group and replicated folder')) {
        New-DfsReplicationGroup -GroupName $GroupName | Out-Null
        New-DfsReplicatedFolder -GroupName $GroupName -FolderName $FolderName | Out-Null
    }
}

if ($PSCmdlet.ShouldProcess($GroupName, "Add members $($allMembers -join ', ')")) {
    $existing = (Get-DfsrMember -GroupName $GroupName -ErrorAction SilentlyContinue).ComputerName
    $new = $allMembers | Where-Object { $_ -notin $existing }
    if ($new) { Add-DfsrMember -GroupName $GroupName -ComputerName $new | Out-Null }
}

foreach ($m in $Member) {
    $conn = Get-DfsrConnection -GroupName $GroupName -ErrorAction SilentlyContinue |
        Where-Object { $_.SourceComputerName -eq $PrimaryMember -and $_.DestinationComputerName -eq $m }
    if (-not $conn -and $PSCmdlet.ShouldProcess("$PrimaryMember <-> $m", 'Create bidirectional connection')) {
        Add-DfsrConnection -GroupName $GroupName -SourceComputerName $PrimaryMember -DestinationComputerName $m | Out-Null
    }
}

if ($PSCmdlet.ShouldProcess($GroupName, "Set memberships (primary $PrimaryMember, staging $stagingMB MB)")) {
    Set-DfsrMembership -GroupName $GroupName -FolderName $FolderName -ComputerName $PrimaryMember `
        -ContentPath $ContentPath -PrimaryMember $true -StagingPathQuotaInMB $stagingMB -Force | Out-Null
    foreach ($m in $Member) {
        Set-DfsrMembership -GroupName $GroupName -FolderName $FolderName -ComputerName $m `
            -ContentPath $ContentPath -StagingPathQuotaInMB $stagingMB -Force | Out-Null
    }
    Update-DfsrConfigurationFromAD -ComputerName $allMembers
}

Get-DfsrMembership -GroupName $GroupName -ErrorAction SilentlyContinue |
    Format-Table ComputerName, FolderName, ContentPath, PrimaryMember, StagingPathQuotaInMB -AutoSize
