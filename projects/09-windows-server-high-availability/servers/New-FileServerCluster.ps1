<#
.SYNOPSIS
    Validates and creates the two-node failover cluster FS-CLU01 with a clustered
    general-use file server FS01 (project 09-windows-server-high-availability).

.DESCRIPTION
    1. Installs Failover-Clustering and FS-FileServer on both nodes.
    2. Runs Test-Cluster and stops on failures (the report path is printed).
    3. New-Cluster FS-CLU01 with static address 10.0.100.20, -NoStorage.
    4. Adds the iSCSI disks, sets the 1 GB disk as disk witness (node majority + disk
       witness = 3 votes, survives loss of one node or the witness).
    5. Names and roles the cluster networks:
          CLIENT  10.0.100.0/24  ClusterAndClient (3)
          CLUSTER 10.0.120.0/24  Cluster only     (1)
          ISCSI-A / ISCSI-B      None             (0)  - storage traffic only
    6. Adds the clustered file server FS01 (10.0.100.25) on the data disk and creates a
       continuously available share \\FS01\Projects with access-based enumeration.

    Run on SRV-FSN01 as a domain admin (or with rights to create the CNO in OU=Servers).

    Static review only - not executed on an emulator.

.EXAMPLE
    .\New-FileServerCluster.ps1 -WhatIf
#>
#Requires -Version 5.1
#Requires -RunAsAdministrator
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param(
    [ValidateNotNullOrEmpty()][string[]]$Node = @('SRV-FSN01', 'SRV-FSN02'),
    [ValidateNotNullOrEmpty()][string]$ClusterName = 'FS-CLU01',
    [ValidatePattern('^\d{1,3}(\.\d{1,3}){3}$')][string]$ClusterAddress = '10.0.100.20',
    [ValidateNotNullOrEmpty()][string]$FileServerName = 'FS01',
    [ValidatePattern('^\d{1,3}(\.\d{1,3}){3}$')][string]$FileServerAddress = '10.0.100.25',
    [ValidateNotNullOrEmpty()][string]$ShareName = 'Projects',
    [ValidateNotNullOrEmpty()][string]$ShareGroup = 'CORP\GG-Projects-RW'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

foreach ($n in $Node) {
    if ($PSCmdlet.ShouldProcess($n, 'Install Failover-Clustering, FS-FileServer, FS-DFS-Replication')) {
        Invoke-Command -ComputerName $n -ScriptBlock {
            Install-WindowsFeature -Name Failover-Clustering, FS-FileServer, FS-DFS-Replication -IncludeManagementTools | Out-Null
        }
    }
}
Import-Module FailoverClusters

if (-not (Get-Cluster -Name $ClusterName -ErrorAction SilentlyContinue)) {
    if ($PSCmdlet.ShouldProcess(($Node -join ', '), 'Run cluster validation')) {
        $report = Test-Cluster -Node $Node -Include 'Inventory', 'Network', 'System Configuration', 'Storage'
        Write-Output "Validation report: $($report.FullName)"
    }
    if ($PSCmdlet.ShouldProcess($ClusterName, "Create cluster at $ClusterAddress")) {
        New-Cluster -Name $ClusterName -Node $Node -StaticAddress $ClusterAddress -NoStorage | Out-Null
    }
}

# The 1 GB LUN becomes the witness, the large LUN the data disk (sizes from Install-IscsiTargetServer.ps1)
foreach ($disk in @(Get-ClusterAvailableDisk -Cluster $ClusterName)) {
    $isWitness = $disk.Size -le 2GB
    $newName = if ($isWitness) { 'Witness' } else { 'FS01-Data' }
    if ($PSCmdlet.ShouldProcess("$($disk.Name) ($([math]::Round($disk.Size / 1GB)) GB)", "Add to cluster as $newName")) {
        $resource = $disk | Add-ClusterDisk
        $resource.Name = $newName
    }
}
if ((Get-ClusterResource -Cluster $ClusterName -Name 'Witness' -ErrorAction SilentlyContinue) -and
    $PSCmdlet.ShouldProcess($ClusterName, 'Quorum: node majority + disk witness')) {
    Set-ClusterQuorum -Cluster $ClusterName -DiskWitness 'Witness' | Out-Null
}

$roles = @{ '10.0.100.0' = @('CLIENT', 3); '10.0.120.0' = @('CLUSTER', 1); '10.0.110.0' = @('ISCSI-A', 0); '10.0.111.0' = @('ISCSI-B', 0) }
foreach ($net in Get-ClusterNetwork -Cluster $ClusterName) {
    $entry = $roles[$net.Address]
    if ($entry -and $PSCmdlet.ShouldProcess($net.Name, "Rename $($entry[0]), role $($entry[1])")) {
        $net.Name = $entry[0]
        $net.Role = $entry[1]
    }
}

if (-not (Get-ClusterGroup -Cluster $ClusterName -Name $FileServerName -ErrorAction SilentlyContinue) -and
    $PSCmdlet.ShouldProcess($FileServerName, "Add clustered file server at $FileServerAddress on FS01-Data")) {
    Add-ClusterFileServerRole -Cluster $ClusterName -Name $FileServerName -Storage 'FS01-Data' -StaticAddress $FileServerAddress | Out-Null
}

$owner = (Get-ClusterGroup -Cluster $ClusterName -Name $FileServerName).OwnerNode.Name
if ($PSCmdlet.ShouldProcess("\\$FileServerName\$ShareName", 'Create continuously available share')) {
    Invoke-Command -ComputerName $owner -ScriptBlock {
        param($scope, $share, $group)
        $vol = Get-Volume -FileSystemLabel 'FS01-Data'
        $root = '{0}:\Shares\{1}' -f $vol.DriveLetter, $share
        New-Item -Path $root -ItemType Directory -Force | Out-Null
        if (-not (Get-SmbShare -Name $share -ScopeName $scope -ErrorAction SilentlyContinue)) {
            New-SmbShare -Name $share -Path $root -ScopeName $scope -ContinuouslyAvailable $true `
                -FolderEnumerationMode AccessBased -FullAccess 'CORP\Domain Admins' -ChangeAccess $group | Out-Null
        }
    } -ArgumentList $FileServerName, $ShareName, $ShareGroup
}

Get-ClusterNetwork -Cluster $ClusterName | Format-Table Name, Address, Role -AutoSize | Out-String | Write-Output
Get-ClusterQuorum -Cluster $ClusterName | Format-List | Out-String | Write-Output
