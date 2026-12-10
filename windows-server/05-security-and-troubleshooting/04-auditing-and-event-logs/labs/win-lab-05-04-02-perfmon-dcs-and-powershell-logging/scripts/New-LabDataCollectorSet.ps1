<#
.SYNOPSIS
    Creates the lab performance baseline data collector set, a CPU/memory alert and an event-triggered task.

.DESCRIPTION
    Uses logman.exe and the ScheduledTasks module to create:
      1. LAB-Baseline   - counter data collector set (CPU, memory, disk latency/queue, network,
                          LSASS/process counters), 15-second samples, binary circular log of 512 MB
                          in C:\PerfLogs\LAB-Baseline, started immediately.
      2. LAB-Alert      - performance counter alert: % Processor Time > CpuThreshold or Available
                          MBytes < MemoryThresholdMB, sampled every 15 seconds, logged to the
                          Microsoft-Windows-Diagnosis-PLA/Operational event log.
      3. LAB-PerfAlert-Forward - scheduled task triggered by the PLA alert event (ID 2031) that writes
                          a warning (ID 900, source LabPerfAlert) to the Application log, so that Windows
                          Event Forwarding delivers it to the collector.
    Supports -WhatIf and -Confirm.

.PARAMETER CpuThreshold
    CPU alert threshold in percent. Default: 85.

.PARAMETER MemoryThresholdMB
    Available memory alert threshold in MB. Default: 300.

.EXAMPLE
    .\New-LabDataCollectorSet.ps1 -WhatIf

.EXAMPLE
    .\New-LabDataCollectorSet.ps1 -CpuThreshold 80 -Verbose

.NOTES
    Lab: win-lab-05-04-02-perfmon-dcs-and-powershell-logging. Run elevated on SRV01.
    Reference: logman.exe documentation on Microsoft Learn.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
param(
    [Parameter()]
    [ValidateRange(10, 100)]
    [int]$CpuThreshold = 85,

    [Parameter()]
    [ValidateRange(50, 65536)]
    [int]$MemoryThresholdMB = 300
)

$counters = @(
    '\Processor(_Total)\% Processor Time', '\System\Processor Queue Length',
    '\Memory\Available MBytes', '\Memory\Pages/sec', '\Memory\Committed Bytes',
    '\PhysicalDisk(*)\Avg. Disk sec/Read', '\PhysicalDisk(*)\Avg. Disk sec/Write', '\PhysicalDisk(*)\Current Disk Queue Length',
    '\Network Interface(*)\Bytes Total/sec', '\Process(*)\% Processor Time', '\Process(*)\Private Bytes', '\Process(*)\ID Process'
)

function Invoke-Logman {
    param([string[]]$Arguments)
    $output = & logman.exe @Arguments 2>&1
    if ($LASTEXITCODE -ne 0) { throw "logman $($Arguments[0..1] -join ' ') failed: $output" }
}

try {
    if ($PSCmdlet.ShouldProcess('LAB-Baseline', 'Create and start counter data collector set')) {
        New-Item -Path C:\PerfLogs\LAB-Baseline -ItemType Directory -Force | Out-Null
        & logman.exe stop LAB-Baseline 2>&1 | Out-Null
        & logman.exe delete LAB-Baseline 2>&1 | Out-Null
        Invoke-Logman -Arguments (@('create', 'counter', 'LAB-Baseline', '-c') + $counters +
            @('-si', '00:00:15', '-f', 'bincirc', '-max', '512', '-o', 'C:\PerfLogs\LAB-Baseline\baseline'))
        Invoke-Logman -Arguments @('start', 'LAB-Baseline')
    }

    if ($PSCmdlet.ShouldProcess('LAB-Alert', "Create alert CPU > $CpuThreshold % or Available MB < $MemoryThresholdMB")) {
        & logman.exe stop LAB-Alert 2>&1 | Out-Null
        & logman.exe delete LAB-Alert 2>&1 | Out-Null
        Invoke-Logman -Arguments @('create', 'alert', 'LAB-Alert', '-th',
            "\Processor(_Total)\% Processor Time>$CpuThreshold", "\Memory\Available MBytes<$MemoryThresholdMB",
            '-si', '00:00:15', '-el')
        Invoke-Logman -Arguments @('start', 'LAB-Alert')
    }

    if ($PSCmdlet.ShouldProcess('LAB-PerfAlert-Forward', 'Register event-triggered scheduled task')) {
        $class = Get-CimClass -Namespace Root/Microsoft/Windows/TaskScheduler -ClassName MSFT_TaskEventTrigger
        $trigger = New-CimInstance -CimClass $class -ClientOnly
        $trigger.Enabled = $true
        $trigger.Subscription = '<QueryList><Query Id="0" Path="Microsoft-Windows-Diagnosis-PLA/Operational">' +
        '<Select Path="Microsoft-Windows-Diagnosis-PLA/Operational">*[System[(EventID=2031)]]</Select></Query></QueryList>'
        $action = New-ScheduledTaskAction -Execute 'eventcreate.exe' `
            -Argument '/T WARNING /ID 900 /L APPLICATION /SO LabPerfAlert /D "Performance alert LAB-Alert tripped on this server - see Diagnosis-PLA/Operational event 2031"'
        $principal = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
        Register-ScheduledTask -TaskName 'LAB-PerfAlert-Forward' -TaskPath '\Lab\' -Trigger $trigger -Action $action `
            -Principal $principal -Description 'Lab 05-04-02: turn PLA alert 2031 into Application event 900' -Force | Out-Null
    }

    & logman.exe query | Select-String -Pattern 'LAB-'
}
catch {
    Write-Error -Message "Data collector set configuration failed: $($_.Exception.Message)"
    exit 1
}
