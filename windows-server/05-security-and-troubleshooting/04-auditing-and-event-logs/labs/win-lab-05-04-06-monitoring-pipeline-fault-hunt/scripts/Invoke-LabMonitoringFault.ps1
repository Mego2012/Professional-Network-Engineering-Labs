#Requires -RunAsAdministrator
<#
.SYNOPSIS
    ANSWER KEY - injects the six monitoring faults of win-lab-05-04-06 on SRV01.
.DESCRIPTION
    F1 Lab-Baseline gets a run duration of 1 minute (collects one minute per start, then stops)
    F2 Lab-CpuAlert threshold changed to an unreachable value (> 850 %)
    F3 Lab-CpuAlert event-log action switched off
    F4 Microsoft-Windows-Diagnosis-PLA/Operational log disabled
    F5 System Insights: CPU capacity forecasting disabled, volume forecasting schedule disabled
    F6 WinRM inbound rule (HTTP) limited to 10.0.100.99 - the WAC gateway 10.0.100.30 is locked out
    Supports -WhatIf.
#>
[CmdletBinding(SupportsShouldProcess)]
param([Parameter(Mandatory)] [ValidateSet('F1', 'F2', 'F3', 'F4', 'F5', 'F6')] [string[]] $Fault)
$ErrorActionPreference = 'Stop'

foreach ($f in $Fault) {
    if (-not $PSCmdlet.ShouldProcess($f, 'Inject')) { continue }
    switch ($f) {
        'F1' { logman.exe stop Lab-Baseline | Out-Null; logman.exe update counter Lab-Baseline -rf 00:01:00 | Out-Null; logman.exe start Lab-Baseline | Out-Null }
        'F2' { logman.exe stop Lab-CpuAlert | Out-Null; logman.exe update alert Lab-CpuAlert -th '\Processor(_Total)\% Processor Time>850' | Out-Null; logman.exe start Lab-CpuAlert | Out-Null }
        'F3' { logman.exe stop Lab-CpuAlert | Out-Null; logman.exe update alert Lab-CpuAlert --el | Out-Null; logman.exe start Lab-CpuAlert | Out-Null }
        'F4' { wevtutil.exe sl Microsoft-Windows-Diagnosis-PLA/Operational /e:false }
        'F5' {
            Disable-InsightsCapability -Name 'CPU capacity forecasting' -Confirm:$false
            Disable-InsightsCapabilitySchedule -Name 'Volume consumption forecasting' -Confirm:$false
        }
        'F6' { Set-NetFirewallRule -Name WINRM-HTTP-In-TCP -RemoteAddress 10.0.100.99 }
    }
    Write-Output "Injected $f"
}
