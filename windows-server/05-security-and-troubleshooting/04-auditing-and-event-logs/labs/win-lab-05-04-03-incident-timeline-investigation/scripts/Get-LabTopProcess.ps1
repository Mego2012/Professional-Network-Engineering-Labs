<#
.SYNOPSIS
    Identifies the processes behind high CPU or memory use, with owner, parent and command line (read-only).

.DESCRIPTION
    Samples \Process(*)\% Processor Time and \Process(*)\ID Process with Get-Counter, normalises CPU
    to percent of the whole machine, joins the PID with Win32_Process to show the owner, the parent
    process, the command line and the working set, and - when the process was started by Task
    Scheduler (parent svchost.exe hosting Schedule) - lists scheduled tasks whose action matches the
    executable. Nothing is changed.

.PARAMETER ComputerName
    Computer to inspect. Default: local computer.

.PARAMETER Top
    Number of processes to return. Default: 5.

.EXAMPLE
    .\Get-LabTopProcess.ps1 -ComputerName SRV01 | Format-List

.NOTES
    Lab: win-lab-05-04-03-incident-timeline-investigation. Requires CIM/WinRM and performance counter
    access on the target.
#>
[CmdletBinding()]
param(
    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$ComputerName = $env:COMPUTERNAME,

    [Parameter()]
    [ValidateRange(1, 50)]
    [int]$Top = 5
)

$cores = (Get-CimInstance -ClassName Win32_ComputerSystem -ComputerName $ComputerName).NumberOfLogicalProcessors
$sample = Get-Counter -ComputerName $ComputerName -Counter '\Process(*)\% Processor Time', '\Process(*)\ID Process' -SampleInterval 2 -MaxSamples 3
$byInstance = $sample.CounterSamples | Group-Object -Property InstanceName

$usage = foreach ($group in $byInstance) {
    if ($group.Name -in '_total', 'idle') { continue }
    $cpu = ($group.Group | Where-Object Path -Like '*% processor time' | Measure-Object -Property CookedValue -Average).Average / $cores
    $processId = ($group.Group | Where-Object Path -Like '*id process' | Select-Object -Last 1).CookedValue
    [pscustomobject]@{ Instance = $group.Name; ProcessId = [int]$processId; Cpu = [math]::Round($cpu, 1) }
}

$processes = Get-CimInstance -ClassName Win32_Process -ComputerName $ComputerName
$tasks = Get-ScheduledTask -CimSession $ComputerName -ErrorAction SilentlyContinue

foreach ($u in $usage | Sort-Object -Property Cpu -Descending | Select-Object -First $Top) {
    $p = $processes | Where-Object ProcessId -EQ $u.ProcessId
    $parent = $processes | Where-Object ProcessId -EQ $p.ParentProcessId
    $owner = if ($p) { Invoke-CimMethod -InputObject $p -MethodName GetOwner -ErrorAction SilentlyContinue } else { $null }
    $matchingTasks = if ($p.ExecutablePath) {
        $tasks | Where-Object { $_.Actions.Execute -and ($p.ExecutablePath -like "*$(Split-Path -Path $_.Actions.Execute[0] -Leaf)") } |
            ForEach-Object { "$($_.TaskPath)$($_.TaskName)" }
    }
    [pscustomobject]@{
        ComputerName   = $ComputerName
        Process        = $u.Instance
        ProcessId      = $u.ProcessId
        CpuPercent     = $u.Cpu
        WorkingSetMB   = [math]::Round($p.WorkingSetSize / 1MB)
        Owner          = $(if ($owner) { "$($owner.Domain)\$($owner.User)" } else { '' })
        Parent         = "$($parent.Name) ($($p.ParentProcessId))"
        CommandLine    = $p.CommandLine
        CandidateTasks = ($matchingTasks | Select-Object -First 5) -join '; '
    }
}
