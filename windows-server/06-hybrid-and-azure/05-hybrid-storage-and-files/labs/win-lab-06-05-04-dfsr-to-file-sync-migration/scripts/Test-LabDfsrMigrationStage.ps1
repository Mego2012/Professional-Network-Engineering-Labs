#Requires -Modules DFSR, DFSN
<#
.SYNOPSIS
    Read-only gate checks for the DFS-R to Azure File Sync migration in win-lab-06-05-04.
.DESCRIPTION
    -Stage PreFlight     DFS-R backlog is zero in both directions and both memberships are enabled.
    -Stage HubUploaded   The hub has a completed upload session (event 9102, HResult 0, no per-item errors).
    -Stage BranchCutover The branch DFS-R membership is disabled before its server endpoint is created.
    -Stage Retired       The replication group no longer exists; the namespace still has its folder targets.
    Each check prints PASS/FAIL; the script changes nothing.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)] [ValidateSet('PreFlight', 'HubUploaded', 'BranchCutover', 'Retired')] [string] $Stage,
    [string] $GroupName = 'RG-Projects',
    [string] $FolderName = 'Projects',
    [string] $Hub = 'SRV-FS01',
    [string] $Branch = 'SRV-BR01',
    [string] $NamespaceFolder = '\\corp.example.com\files\Projects'
)

function Write-Gate([string] $Name, [bool] $Ok, [string] $Detail) {
    [pscustomobject]@{ Gate = $Name; Result = if ($Ok) { 'PASS' } else { 'FAIL' }; Detail = $Detail }
}

switch ($Stage) {
    'PreFlight' {
        foreach ($pair in @(@($Hub, $Branch), @($Branch, $Hub))) {
            $count = (Get-DfsrBacklog -GroupName $GroupName -FolderName $FolderName -SourceComputerName $pair[0] `
                    -DestinationComputerName $pair[1] -ErrorAction SilentlyContinue | Measure-Object).Count
            Write-Gate "Backlog $($pair[0]) -> $($pair[1])" ($count -eq 0) "$count file(s)"
        }
        $m = Get-DfsrMembership -GroupName $GroupName
        Write-Gate 'Both memberships enabled' (@($m | Where-Object Enabled).Count -eq 2) (($m | ForEach-Object { "$($_.ComputerName)=$($_.Enabled)" }) -join ', ')
    }
    'HubUploaded' {
        $ev = Get-WinEvent -ComputerName $Hub -FilterHashtable @{ LogName = 'Microsoft-FileSync-Agent/Telemetry'; Id = 9102 } -MaxEvents 20 -ErrorAction SilentlyContinue |
            Where-Object { $_.Message -match 'SyncDirection:\s*Upload' } | Select-Object -First 1
        $ok = $ev -and $ev.Message -match 'HResult:\s*0\b' -and $ev.Message -match 'PerItemErrorCount:\s*0\b'
        Write-Gate 'Hub upload session clean' ([bool]$ok) $(if ($ev) { $ev.TimeCreated } else { 'no 9102 upload event yet' })
    }
    'BranchCutover' {
        $b = Get-DfsrMembership -GroupName $GroupName -ComputerName $Branch
        Write-Gate 'Branch membership disabled' (-not $b.Enabled) "Enabled=$($b.Enabled)"
    }
    'Retired' {
        $rg = Get-DfsReplicationGroup -GroupName $GroupName -ErrorAction SilentlyContinue
        Write-Gate 'Replication group removed' (-not $rg) $(if ($rg) { 'still present' } else { 'absent' })
        $t = Get-DfsnFolderTarget -Path $NamespaceFolder -ErrorAction SilentlyContinue
        Write-Gate 'Namespace targets online' (@($t | Where-Object State -eq 'Online').Count -ge 2) (($t.TargetPath) -join ', ')
    }
}
