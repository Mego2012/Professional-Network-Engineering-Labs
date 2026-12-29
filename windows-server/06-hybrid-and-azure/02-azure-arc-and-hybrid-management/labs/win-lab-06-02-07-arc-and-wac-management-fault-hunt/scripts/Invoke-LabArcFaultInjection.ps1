<#
.SYNOPSIS
    Injects (or restores) the server-side faults of the Arc management fault hunt. FOR THE PARTNER / INSTRUCTOR.

.DESCRIPTION
    Lab win-lab-06-02-07-arc-and-wac-management-fault-hunt. Run elevated on the server named in the table. The previous
    values are saved to C:\ArcLab\fault-state-<fault>.json so -Restore can put them back.
      F1  (SRV-ARC02)  proxy.url set to a non-existent proxy http://10.0.100.250:3128 -> agent Disconnected
      F2  (SRV-ARC01)  extensions.allowlist limited to CustomScriptExtension -> AMA cannot be (re)installed
      F3  (SRV-ARC01)  guestconfiguration.enabled false -> Machine Configuration stops reporting
      F4  (SRV-ARC01)  Windows Update policy: automatic install every day 03:00 -> patches and reboots outside the window
    F5 (Azure role) and F6 (RBCD on DC01) are injected by hand - see the lab README, Task 2.

.PARAMETER Fault
    F1 | F2 | F3 | F4.

.PARAMETER Restore
    Undo the fault from the saved state.

.EXAMPLE
    .\Invoke-LabArcFaultInjection.ps1 -Fault F2 -WhatIf

.NOTES
    Lab: win-lab-06-02-07-arc-and-wac-management-fault-hunt. Validation status: static review - not executed.
    Lab systems only.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateSet('F1', 'F2', 'F3', 'F4')]
    [string]$Fault,

    [switch]$Restore
)

$ErrorActionPreference = 'Stop'
$agent = Join-Path $env:ProgramFiles 'AzureConnectedMachineAgent\azcmagent.exe'
$stateDir = 'C:\ArcLab'
$null = New-Item -ItemType Directory -Path $stateDir -Force
$stateFile = Join-Path $stateDir "fault-state-$Fault.json"
$au = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'

function Get-AgentSetting([string]$Name) {
    $line = & $agent config get $Name 2>$null | Select-Object -Last 1
    if ($line) { ($line -split ':', 2)[-1].Trim() } else { '' }
}

$map = @{
    F1 = @{ Setting = 'proxy.url'; Value = 'http://10.0.100.250:3128' }
    F2 = @{ Setting = 'extensions.allowlist'; Value = 'Microsoft.Compute/CustomScriptExtension' }
    F3 = @{ Setting = 'guestconfiguration.enabled'; Value = 'false' }
}

if ($Fault -in 'F1', 'F2', 'F3') {
    $s = $map[$Fault]
    if ($Restore) {
        $old = (Get-Content $stateFile -Raw | ConvertFrom-Json).Previous
        if ($PSCmdlet.ShouldProcess($s.Setting, "Restore '$old'")) {
            if ([string]::IsNullOrWhiteSpace($old)) { & $agent config clear $s.Setting } else { & $agent config set $s.Setting $old }
        }
    } else {
        @{ Previous = (Get-AgentSetting $s.Setting) } | ConvertTo-Json | Set-Content $stateFile
        if ($PSCmdlet.ShouldProcess($s.Setting, "Set '$($s.Value)'")) { & $agent config set $s.Setting $s.Value }
    }
    if ($Fault -eq 'F1' -and $PSCmdlet.ShouldProcess('himds', 'Restart agent services')) { Restart-Service himds -Force }
}

if ($Fault -eq 'F4') {
    if ($Restore) {
        if ($PSCmdlet.ShouldProcess($au, 'Remove injected Windows Update policy values')) {
            foreach ($n in 'NoAutoUpdate', 'AUOptions', 'ScheduledInstallDay', 'ScheduledInstallTime') { Remove-ItemProperty -Path $au -Name $n -ErrorAction SilentlyContinue }
        }
    } elseif ($PSCmdlet.ShouldProcess($au, 'Automatic install daily 03:00')) {
        $null = New-Item -Path $au -Force
        Set-ItemProperty -Path $au -Name NoAutoUpdate -Value 0 -Type DWord
        Set-ItemProperty -Path $au -Name AUOptions -Value 4 -Type DWord           # auto download and schedule the install
        Set-ItemProperty -Path $au -Name ScheduledInstallDay -Value 0 -Type DWord # every day
        Set-ItemProperty -Path $au -Name ScheduledInstallTime -Value 3 -Type DWord
    }
}
Write-Output "$Fault $(if ($Restore) { 'restored' } else { 'injected' }) on $env:COMPUTERNAME."
