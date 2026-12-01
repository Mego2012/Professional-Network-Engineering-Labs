#Requires -Version 5.1
#Requires -Modules FailoverClusters
<#
.SYNOPSIS
    Read-only health summary of a failover cluster.

.DESCRIPTION
    Shows node state and votes, quorum configuration, network roles, group owners
    and states, and the latest FailoverClustering events 1069, 1135, 1177, 1194,
    1205 and 1254 from each node. With -ClusterLogPath it also generates the
    cluster log for the last N minutes on all nodes.

.PARAMETER ClusterName
    Cluster to query.

.PARAMETER ClusterLogPath
    Optional folder for Get-ClusterLog output.

.PARAMETER Minutes
    Time span for the cluster log. Default 30.

.EXAMPLE
    .\Get-LabClusterHealth.ps1 -ClusterName CLU01

.EXAMPLE
    .\Get-LabClusterHealth.ps1 -ClusterName CLU01 -ClusterLogPath C:\Temp\ClusterLogs -Minutes 15

.NOTES
    Lab: win-lab-04-05-failover-cluster-fs.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][ValidatePattern('^[A-Za-z0-9-]{1,15}$')][string]$ClusterName,
    [ValidatePattern('^[A-Za-z]:\\')][string]$ClusterLogPath,
    [ValidateRange(1, 1440)][int]$Minutes = 30
)

$cluster = Get-Cluster -Name $ClusterName
$cluster | Format-List Name, Domain, DynamicQuorum, WitnessDynamicWeight

$nodes = Get-ClusterNode -Cluster $ClusterName
$nodes | Format-Table Name, State, NodeWeight, DynamicWeight -AutoSize
Get-ClusterQuorum -Cluster $ClusterName | Format-List Cluster, QuorumResource
Get-ClusterNetwork -Cluster $ClusterName | Format-Table Name, Address, Role, State -AutoSize
Get-ClusterGroup -Cluster $ClusterName | Format-Table Name, OwnerNode, State -AutoSize

$ids = 1069, 1135, 1177, 1194, 1205, 1254
foreach ($n in $nodes | Where-Object State -eq 'Up') {
    Get-WinEvent -ComputerName $n.Name -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-FailoverClustering'; Id = $ids } `
        -MaxEvents 10 -ErrorAction SilentlyContinue |
        Select-Object @{ n = 'Node'; e = { $n.Name } }, TimeCreated, Id, @{ n = 'Message'; e = { ($_.Message -split "`n")[0] } }
}

if ($ClusterLogPath -and $PSCmdlet.ShouldProcess($ClusterLogPath, "Generate cluster log for last $Minutes minutes")) {
    New-Item -Path $ClusterLogPath -ItemType Directory -Force | Out-Null
    Get-ClusterLog -Cluster $ClusterName -Destination $ClusterLogPath -TimeSpan $Minutes -UseLocalTime | Out-Null
    Get-ChildItem -Path $ClusterLogPath -Filter '*.log' | Format-Table Name, Length -AutoSize
}
