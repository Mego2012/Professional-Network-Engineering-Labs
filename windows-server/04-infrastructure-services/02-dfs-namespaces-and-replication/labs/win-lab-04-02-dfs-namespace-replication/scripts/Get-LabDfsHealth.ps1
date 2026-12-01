#Requires -Version 5.1
#Requires -Modules DFSR
<#
.SYNOPSIS
    Reports DFSR health for a replication group.

.DESCRIPTION
    For every connection in the group: backlog count. For every member: the
    latest DFS Replication events of interest (2212, 2213, 4012, 4102, 4104,
    4202, 4204, 5002, 5008). Optionally writes an HTML health report and runs a
    propagation test (which creates a small test file in the replicated folder).

.PARAMETER GroupName
    Replication group.

.PARAMETER FolderName
    Replicated folder.

.PARAMETER ReportPath
    Folder for the HTML health report.

.PARAMETER PropagationTest
    Start a propagation test and write a propagation report to ReportPath.

.EXAMPLE
    .\Get-LabDfsHealth.ps1 -GroupName RG-Projects -FolderName Projects -ReportPath C:\Reports -PropagationTest

.NOTES
    Lab: win-lab-04-02-dfs-namespace-replication.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][ValidateNotNullOrEmpty()][string]$GroupName,
    [Parameter(Mandatory)][ValidateNotNullOrEmpty()][string]$FolderName,
    [ValidatePattern('^[A-Za-z]:\\')][string]$ReportPath,
    [switch]$PropagationTest
)

$members = (Get-DfsrMember -GroupName $GroupName).ComputerName
$eventIds = 2212, 2213, 4012, 4102, 4104, 4202, 4204, 5002, 5008

foreach ($conn in Get-DfsrConnection -GroupName $GroupName) {
    $backlog = Get-DfsrBacklog -GroupName $GroupName -FolderName $FolderName `
        -SourceComputerName $conn.SourceComputerName -DestinationComputerName $conn.DestinationComputerName `
        -ErrorAction SilentlyContinue
    [pscustomobject]@{
        Source      = $conn.SourceComputerName
        Destination = $conn.DestinationComputerName
        Backlog     = @($backlog).Count
    }
}

foreach ($m in $members) {
    Get-WinEvent -ComputerName $m -FilterHashtable @{ LogName = 'DFS Replication'; Id = $eventIds } -MaxEvents 10 `
        -ErrorAction SilentlyContinue |
        Select-Object @{ n = 'Member'; e = { $m } }, TimeCreated, Id, LevelDisplayName,
        @{ n = 'Message'; e = { ($_.Message -split "`n")[0] } }
}

if ($ReportPath) {
    if (-not (Test-Path -Path $ReportPath) -and $PSCmdlet.ShouldProcess($ReportPath, 'Create report folder')) {
        New-Item -Path $ReportPath -ItemType Directory | Out-Null
    }
    if ($PSCmdlet.ShouldProcess($ReportPath, 'Write DFSR health report')) {
        Write-DfsrHealthReport -GroupName $GroupName -ReferenceComputerName $members[0] -MemberComputerName $members -Path $ReportPath
    }
    if ($PropagationTest -and $PSCmdlet.ShouldProcess($FolderName, 'Start propagation test (creates a test file)')) {
        Start-DfsrPropagationTest -GroupName $GroupName -FolderName $FolderName -ReferenceComputerName $members[0]
        Write-Verbose 'Waiting 120 s for the test file to propagate.'
        Start-Sleep -Seconds 120
        Write-DfsrPropagationReport -GroupName $GroupName -FolderName $FolderName -ReferenceComputerName $members[0] -Path $ReportPath
    }
}
