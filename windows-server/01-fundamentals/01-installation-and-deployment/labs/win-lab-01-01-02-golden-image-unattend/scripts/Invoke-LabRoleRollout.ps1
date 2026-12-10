<#
.SYNOPSIS
    Installs a different role set on many servers in parallel from one CSV and writes a rollout report.

.DESCRIPTION
    Implements Task 6 of lab win-lab-01-01-02-golden-image-unattend. Reads rollout.csv
    (ComputerName,Features - features separated by ';'), opens one PSSession per server and runs
    Install-WindowsFeature in parallel with Invoke-Command (ThrottleLimit). Each server reports its own
    result object; unreachable servers are reported as failed instead of stopping the run.
    -WhatIf is forwarded to Install-WindowsFeature on every target, so a dry run shows the full plan.

.PARAMETER CsvPath
    Rollout definition. Default: rollout.csv next to this script.

.PARAMETER Credential
    Credential valid on every target (workgroup: the shared local Administrator, use .\Administrator).

.PARAMETER Source
    Optional feature source path ON THE TARGET (e.g. D:\sources\sxs from a mounted ISO).

.PARAMETER ThrottleLimit
    Maximum concurrent targets, default 8.

.PARAMETER ReportPath
    CSV report. Default .\RoleRollout-<yyyyMMdd-HHmm>.csv

.EXAMPLE
    .\Invoke-LabRoleRollout.ps1 -Credential (Get-Credential .\Administrator) -WhatIf

.NOTES
    Lab: win-lab-01-01-02-golden-image-unattend. Validation status: static review - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateScript({ Test-Path -Path $_ -PathType Leaf })]
    [string]$CsvPath = (Join-Path -Path $PSScriptRoot -ChildPath 'rollout.csv'),

    [Parameter(Mandatory)]
    [System.Management.Automation.PSCredential]
    [System.Management.Automation.Credential()]
    $Credential,

    [string]$Source,

    [ValidateRange(1, 64)]
    [int]$ThrottleLimit = 8,

    [ValidateNotNullOrEmpty()]
    [string]$ReportPath = (Join-Path -Path (Get-Location) -ChildPath ('RoleRollout-{0:yyyyMMdd-HHmm}.csv' -f (Get-Date)))
)

$ErrorActionPreference = 'Stop'

$plan = @{}
foreach ($row in Import-Csv -Path $CsvPath) {
    $plan[$row.ComputerName.ToUpperInvariant()] = @($row.Features -split ';' | Where-Object { $_ })
}

$sessions = @()
$results = @()
foreach ($name in $plan.Keys) {
    try {
        $sessions += New-PSSession -ComputerName $name -Credential $Credential
    }
    catch {
        $results += [pscustomobject]@{ ComputerName = $name; Success = $false; RestartNeeded = 'n/a'
            Features = $plan[$name] -join ';'; Message = "Session failed: $($_.Exception.Message)" }
    }
}

$dryRun = [bool]$WhatIfPreference
if ($sessions -and $PSCmdlet.ShouldProcess(($sessions.ComputerName -join ', '), 'Install-WindowsFeature (parallel fan-out)')) {
    $dryRun = $false
}

if ($sessions) {
    $results += Invoke-Command -Session $sessions -ThrottleLimit $ThrottleLimit -ScriptBlock {
        $wanted = ($using:plan)[$env:COMPUTERNAME.ToUpperInvariant()]
        $params = @{ Name = $wanted; IncludeManagementTools = $true; WhatIf = $using:dryRun }
        if ($using:Source) { $params.Source = $using:Source }
        try {
            $r = Install-WindowsFeature @params -ErrorAction Stop
            [pscustomobject]@{ ComputerName = $env:COMPUTERNAME; Success = $r.Success
                RestartNeeded = [string]$r.RestartNeeded; Features = $wanted -join ';'; Message = [string]$r.ExitCode }
        }
        catch {
            [pscustomobject]@{ ComputerName = $env:COMPUTERNAME; Success = $false; RestartNeeded = 'n/a'
                Features = $wanted -join ';'; Message = $_.Exception.Message }
        }
    } | Select-Object ComputerName, Success, RestartNeeded, Features, Message
    $sessions | Remove-PSSession
}

$results | Sort-Object ComputerName | Export-Csv -Path $ReportPath -NoTypeInformation -WhatIf:$false
$results | Sort-Object ComputerName | Format-Table -AutoSize
Write-Output ("{0} target(s), {1} failed. Report: {2}" -f $results.Count, @($results | Where-Object { -not $_.Success }).Count, $ReportPath)
