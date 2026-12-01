#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Configures Cluster-Aware Updating (self-updating mode) for a cluster.

.DESCRIPTION
    Installs the CAU tools if missing, adds the clustered CAU role with a monthly
    schedule (default: third Sunday, 03:00), requires all nodes online and allows
    no failed nodes, enables the remote-shutdown firewall rules, then runs a scan
    with the Windows Update plug-in (respects WSUS settings delivered by GPO) and
    shows the last updating run report.

.PARAMETER ClusterName
    Target cluster.

.PARAMETER DayOfWeek
    Day for the updating run.

.PARAMETER WeekOfMonth
    Week(s) of the month (1-5).

.PARAMETER StartTime
    First run (time of day is used for later runs).

.EXAMPLE
    .\Set-LabClusterUpdating.ps1 -ClusterName CLU01 -WhatIf

.NOTES
    Lab: win-lab-04-05-failover-cluster-fs.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][ValidatePattern('^[A-Za-z0-9-]{1,15}$')][string]$ClusterName,
    [ValidateSet('Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday')][string]$DayOfWeek = 'Sunday',
    [ValidateRange(1, 5)][int[]]$WeekOfMonth = @(3),
    [datetime]$StartTime = (Get-Date).Date.AddDays(1).AddHours(3)
)

$ErrorActionPreference = 'Stop'

if (-not (Get-WindowsFeature -Name RSAT-Clustering-PowerShell).Installed) {
    if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Install clustering PowerShell (includes CAU cmdlets)')) {
        Install-WindowsFeature -Name RSAT-Clustering-PowerShell, RSAT-Clustering-AutomationServer | Out-Null
    }
}
Import-Module ClusterAwareUpdating

if (-not (Get-CauClusterRole -ClusterName $ClusterName -ErrorAction SilentlyContinue)) {
    if ($PSCmdlet.ShouldProcess($ClusterName, "Add CAU role: $DayOfWeek, week(s) $($WeekOfMonth -join ','), from $StartTime")) {
        Add-CauClusterRole -ClusterName $ClusterName -DaysOfWeek $DayOfWeek -WeeksOfMonth $WeekOfMonth `
            -StartDate $StartTime -MaxFailedNodes 0 -RequireAllNodesOnline -EnableFirewallRules -Force
    }
}

if ($PSCmdlet.ShouldProcess($ClusterName, 'Scan for applicable updates')) {
    Invoke-CauScan -ClusterName $ClusterName -CauPluginName Microsoft.WindowsUpdatePlugin |
        Format-Table NodeName, UpdateTitle -AutoSize
}

Get-CauClusterRole -ClusterName $ClusterName -ErrorAction SilentlyContinue | Format-Table -AutoSize
Get-CauReport -ClusterName $ClusterName -Last -ErrorAction SilentlyContinue | Format-List ClusterName, RunId, Status, StartTimestamp
