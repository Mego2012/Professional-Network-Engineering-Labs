#Requires -Modules Az.Accounts, Az.Monitor, Az.OperationalInsights
<#
.SYNOPSIS
    win-lab-06-06-04 - creates role-based DCRs (domain controller, file server) in the lab workspace.
.DESCRIPTION
    dcr-role-dc         : Directory Service, DNS Server, DFS Replication errors/warnings; Security 4625, 4740, 4728, 4732,
                          4756 (account lockout and group changes); counters for NTDS and CPU/memory.
    dcr-role-fileserver : System/Application errors; DFSR 2213/4012; SMBServer Operational errors; LogicalDisk counters
                          per instance (so each volume is visible).
    Association is done with Azure Policy by tag (see README task 3). Supports -WhatIf.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string] $ResourceGroup = 'rg-lab-06-06-02',
    [string] $Workspace = 'law-lab-06-06'
)
$ErrorActionPreference = 'Stop'
$law = Get-AzOperationalInsightsWorkspace -ResourceGroupName $ResourceGroup -Name $Workspace

function New-RoleDcr([string] $Name, [string[]] $XPath, [string[]] $Counters) {
    $body = [ordered]@{
        location   = $law.Location
        tags       = @{ lab = 'win-lab-06-06-04' }
        properties = [ordered]@{
            dataSources  = @{
                windowsEventLogs    = @(@{ name = 'events'; streams = @('Microsoft-Event'); xPathQueries = $XPath })
                performanceCounters = @(@{ name = 'perf'; streams = @('Microsoft-Perf'); samplingFrequencyInSeconds = 60; counterSpecifiers = $Counters })
            }
            destinations = @{ logAnalytics = @(@{ name = 'law'; workspaceResourceId = $law.ResourceId }) }
            dataFlows    = @(@{ streams = @('Microsoft-Event', 'Microsoft-Perf'); destinations = @('law') })
        }
    }
    $file = Join-Path $env:TEMP "$Name.json"
    $body | ConvertTo-Json -Depth 8 | Set-Content $file
    if ($PSCmdlet.ShouldProcess($Name, 'Create DCR')) { New-AzDataCollectionRule -Name $Name -ResourceGroupName $ResourceGroup -JsonFilePath $file }
}

New-RoleDcr 'dcr-role-dc' @(
    'Directory Service!*[System[(Level=1 or Level=2 or Level=3)]]',
    'DNS Server!*[System[(Level=1 or Level=2)]]',
    'DFS Replication!*[System[(Level=1 or Level=2)]]',
    'Security!*[System[(EventID=4625 or EventID=4740 or EventID=4728 or EventID=4732 or EventID=4756)]]'
) @('\Processor(_Total)\% Processor Time', '\Memory\Available MBytes', '\NTDS\LDAP Searches/sec', '\NTDS\DRA Pending Replication Synchronizations')

New-RoleDcr 'dcr-role-fileserver' @(
    'System!*[System[(Level=1 or Level=2)]]',
    'Application!*[System[(Level=1 or Level=2)]]',
    'DFS Replication!*[System[(EventID=2213 or EventID=4012)]]',
    'Microsoft-Windows-SMBServer/Operational!*[System[(Level=1 or Level=2)]]'
) @('\LogicalDisk(*)\% Free Space', '\LogicalDisk(*)\Avg. Disk sec/Transfer', '\SMB Server Shares(*)\Avg. sec/Data Request')
