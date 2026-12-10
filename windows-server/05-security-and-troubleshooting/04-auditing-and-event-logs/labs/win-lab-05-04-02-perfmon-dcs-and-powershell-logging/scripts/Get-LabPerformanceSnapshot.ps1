<#
.SYNOPSIS
    Takes a short performance snapshot with Get-Counter and flags values outside common thresholds (read-only).

.DESCRIPTION
    Samples key counters on one or more computers and compares the average with widely used rules
    of thumb (they are starting points, not laws - compare with your own baseline):
      % Processor Time > 85, Processor Queue Length > 2 per core, Available MBytes < 10 % of RAM,
      Avg. Disk sec/Read or Write > 0.020 s, Pages/sec sustained > 1000.
    Also lists the five processes using the most CPU. Nothing is changed.

.PARAMETER ComputerName
    Computers to sample. Default: local computer.

.PARAMETER SampleInterval
    Seconds between samples. Default: 2.

.PARAMETER MaxSamples
    Number of samples. Default: 10.

.EXAMPLE
    .\Get-LabPerformanceSnapshot.ps1 -ComputerName SRV01 -MaxSamples 15

.NOTES
    Lab: win-lab-05-04-02-perfmon-dcs-and-powershell-logging. Requires remote performance counter access
    (Performance Log Users / Administrators, Remote Event Log and Performance firewall rules).
#>
[CmdletBinding()]
param(
    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string[]]$ComputerName = @($env:COMPUTERNAME),

    [Parameter()]
    [ValidateRange(1, 60)]
    [int]$SampleInterval = 2,

    [Parameter()]
    [ValidateRange(2, 300)]
    [int]$MaxSamples = 10
)

foreach ($computer in $ComputerName) {
    $cs = Get-CimInstance -ClassName Win32_ComputerSystem -ComputerName $computer
    $ramMB = [math]::Round($cs.TotalPhysicalMemory / 1MB)
    $cores = $cs.NumberOfLogicalProcessors
    $rules = @(
        @{ Counter = '\Processor(_Total)\% Processor Time'; Limit = 85; Higher = $true },
        @{ Counter = '\System\Processor Queue Length'; Limit = 2 * $cores; Higher = $true },
        @{ Counter = '\Memory\Available MBytes'; Limit = [math]::Round($ramMB * 0.1); Higher = $false },
        @{ Counter = '\Memory\Pages/sec'; Limit = 1000; Higher = $true },
        @{ Counter = '\PhysicalDisk(_Total)\Avg. Disk sec/Read'; Limit = 0.020; Higher = $true },
        @{ Counter = '\PhysicalDisk(_Total)\Avg. Disk sec/Write'; Limit = 0.020; Higher = $true }
    )
    $samples = Get-Counter -ComputerName $computer -Counter $rules.Counter -SampleInterval $SampleInterval -MaxSamples $MaxSamples
    foreach ($rule in $rules) {
        $values = $samples.CounterSamples | Where-Object { $_.Path -like "*$($rule.Counter.ToLower())" } | Select-Object -ExpandProperty CookedValue
        $avg = [math]::Round(($values | Measure-Object -Average).Average, 3)
        $breach = if ($rule.Higher) { $avg -gt $rule.Limit } else { $avg -lt $rule.Limit }
        [pscustomobject]@{
            ComputerName = $computer; Counter = $rule.Counter; Average = $avg
            Threshold = $(if ($rule.Higher) { "> $($rule.Limit)" } else { "< $($rule.Limit)" })
            Status = $(if ($breach) { 'CHECK' } else { 'OK' })
        }
    }

    $proc = Get-Counter -ComputerName $computer -Counter '\Process(*)\% Processor Time' -SampleInterval $SampleInterval -MaxSamples 3
    $proc.CounterSamples | Where-Object { $_.InstanceName -notin '_total', 'idle' } |
        Group-Object -Property InstanceName | ForEach-Object {
            [pscustomobject]@{ Name = $_.Name; Cpu = ($_.Group | Measure-Object -Property CookedValue -Average).Average / $cores }
        } | Sort-Object -Property Cpu -Descending | Select-Object -First 5 | ForEach-Object {
            [pscustomobject]@{
                ComputerName = $computer; Counter = "TopProcess: $($_.Name)"; Average = [math]::Round($_.Cpu, 1)
                Threshold = '% of total CPU'; Status = 'INFO'
            }
        }
}
