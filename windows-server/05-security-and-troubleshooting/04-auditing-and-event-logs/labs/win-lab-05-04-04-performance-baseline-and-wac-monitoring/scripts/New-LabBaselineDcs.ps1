#Requires -RunAsAdministrator
<#
.SYNOPSIS
    win-lab-05-04-04 - creates the 'Lab-Baseline' counter data collector set and the 'Lab-CpuAlert' alert on SRV01,
    and (with -Load) generates CPU, memory or disk load for the triage tasks.
.DESCRIPTION
    Lab-Baseline : 15 s samples, binary circular log (512 MB) in C:\PerfLogs\Lab-Baseline
    Lab-CpuAlert : \Processor(_Total)\% Processor Time > 85, sampled every 15 s, logs event 2031
                   (Microsoft-Windows-Diagnosis-PLA/Operational)
    -Load Cpu|Memory|Disk runs a bounded load generator for -Minutes (default 5) and then stops by itself.
    Supports -WhatIf.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateSet('Cpu', 'Memory', 'Disk')] [string] $Load,
    [int] $Minutes = 5
)
$ErrorActionPreference = 'Stop'

if (-not $Load) {
    $counters = '\Processor(_Total)\% Processor Time', '\System\Processor Queue Length', '\Memory\Available MBytes',
        '\Memory\Pages/sec', '\Memory\Committed Bytes', '\LogicalDisk(*)\Avg. Disk sec/Read', '\LogicalDisk(*)\Avg. Disk sec/Write',
        '\LogicalDisk(*)\Current Disk Queue Length', '\LogicalDisk(*)\% Free Space', '\Network Interface(*)\Bytes Total/sec',
        '\Process(*)\% Processor Time', '\Process(*)\Private Bytes'
    if ($PSCmdlet.ShouldProcess('Lab-Baseline', 'Create and start counter DCS')) {
        logman.exe create counter Lab-Baseline -c $counters -si 00:00:15 -f bincirc -max 512 -o C:\PerfLogs\Lab-Baseline -ow | Out-Null
        logman.exe start Lab-Baseline | Out-Null
    }
    if ($PSCmdlet.ShouldProcess('Lab-CpuAlert', 'Create and start counter alert')) {
        logman.exe create alert Lab-CpuAlert -th '\Processor(_Total)\% Processor Time>85' -si 00:00:15 -el | Out-Null
        logman.exe start Lab-CpuAlert | Out-Null
    }
    logman.exe query
    return
}

$end = (Get-Date).AddMinutes($Minutes)
if (-not $PSCmdlet.ShouldProcess($env:COMPUTERNAME, "$Load load for $Minutes min")) { return }
switch ($Load) {
    'Cpu' {
        $jobs = 1..[Environment]::ProcessorCount | ForEach-Object {
            Start-Job -Name "LabCpu$_" -ArgumentList $end { param($e) while ((Get-Date) -lt $e) { [math]::Sqrt(12345) | Out-Null } }
        }
        $jobs | Wait-Job | Remove-Job
    }
    'Memory' {
        $list = [System.Collections.Generic.List[byte[]]]::new()
        $rng = [Security.Cryptography.RandomNumberGenerator]::Create()   # filling the buffers commits real pages
        while ((Get-Date) -lt $end -and (Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory -gt 300000) {
            $b = New-Object byte[] 100MB; $rng.GetBytes($b); $list.Add($b); Start-Sleep -Seconds 2
        }
        Start-Sleep -Seconds ([math]::Max(0, ($end - (Get-Date)).TotalSeconds)); $list.Clear()
    }
    'Disk' {
        & 'C:\Tools\diskspd.exe' -c4G "-d$($Minutes * 60)" -r -w50 -t4 -o32 -b8K -Sh E:\load.dat
        Remove-Item E:\load.dat -ErrorAction SilentlyContinue
    }
}
