#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Collects failover cluster evidence (cluster log, events, quorum, membership, networks) into one folder.

.DESCRIPTION
    Run on a cluster node (works when the Cluster service is stopped too: the cluster log and the event
    logs are local). Collects:
      - Get-ClusterLog for the local node (or all nodes with -AllNodes) for the last -Minutes, local time
      - System events 1135, 1177, 1069, 1205, 1254, 1564, 1573 and the FailoverClustering/Operational log
      - Get-ClusterQuorum, Get-ClusterNode (State, NodeWeight, DynamicWeight), Get-ClusterNetwork,
        Get-ClusterNetworkInterface, Get-ClusterGroup when the cluster is reachable
      - a compressed archive of the folder
    Read-only towards the cluster; the only writes are the report files (ShouldProcess).

.PARAMETER Destination
    Root folder for reports. Default C:\Reports.

.PARAMETER Minutes
    Time window. Default 30.

.PARAMETER AllNodes
    Generate the cluster log on every reachable node (requires the Cluster service to be running).

.EXAMPLE
    .\Export-LabClusterEvidence.ps1 -Minutes 20 -WhatIf

.NOTES
    Lab: win-lab-04-05-03-cluster-failure-recovery. Static review only - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidatePattern('^[A-Za-z]:\\')][string]$Destination = 'C:\Reports',
    [ValidateRange(1, 1440)][int]$Minutes = 30,
    [switch]$AllNodes
)

$ErrorActionPreference = 'Continue'
Import-Module FailoverClusters
$stamp = Get-Date -Format 'yyyyMMdd-HHmm'
$folder = Join-Path $Destination "ClusterEvidence-$env:COMPUTERNAME-$stamp"
if (-not $PSCmdlet.ShouldProcess($folder, 'Create evidence folder and write reports')) { return }
New-Item -Path $folder -ItemType Directory -Force | Out-Null

if ($AllNodes) { Get-ClusterLog -Destination $folder -TimeSpan $Minutes -UseLocalTime | Out-Null }
else { Get-ClusterLog -Node $env:COMPUTERNAME -Destination $folder -TimeSpan $Minutes -UseLocalTime | Out-Null }

$since = (Get-Date).AddMinutes(-$Minutes)
Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-FailoverClustering'; StartTime = $since } -ErrorAction SilentlyContinue |
    Select-Object TimeCreated, Id, LevelDisplayName, Message | Export-Csv (Join-Path $folder 'system-cluster-events.csv') -NoTypeInformation
Get-WinEvent -FilterHashtable @{ LogName = 'Microsoft-Windows-FailoverClustering/Operational'; StartTime = $since } -ErrorAction SilentlyContinue |
    Select-Object TimeCreated, Id, LevelDisplayName, Message | Export-Csv (Join-Path $folder 'operational.csv') -NoTypeInformation

$state = & {
    "Cluster service: $((Get-Service ClusSvc).Status)"
    try {
        Get-ClusterQuorum | Format-List Cluster, QuorumResource, QuorumType | Out-String
        Get-ClusterNode | Format-Table Name, State, NodeWeight, DynamicWeight -AutoSize | Out-String
        Get-ClusterNetwork | Format-Table Name, Address, Role, State -AutoSize | Out-String
        Get-ClusterNetworkInterface | Format-Table Node, Network, State -AutoSize | Out-String
        Get-ClusterGroup | Format-Table Name, OwnerNode, State -AutoSize | Out-String
        "WitnessDynamicWeight: $((Get-Cluster).WitnessDynamicWeight)"
    }
    catch { "Cluster not reachable from this node: $($_.Exception.Message)" }
}
$state | Out-File (Join-Path $folder 'cluster-state.txt') -Encoding utf8
$state

Compress-Archive -Path (Join-Path $folder '*') -DestinationPath "$folder.zip" -Force
Write-Output "Evidence: $folder.zip"
