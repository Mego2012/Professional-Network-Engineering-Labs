#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Resets the Windows Update client identity and cache and triggers a new scan against WSUS.

.DESCRIPTION
    The documented fix for cloned clients (duplicate SusClientId) and corrupted client caches:
      - sets wuauserv to Manual (its default) if it was disabled, stops wuauserv and BITS
      - deletes SusClientId, SusClientIdValidation, PingID and AccountDomainSid
      - with -ClearCache renames C:\Windows\SoftwareDistribution (download cache and DataStore)
      - starts the services, refreshes policy and starts a scan (UsoClient StartScan)
    The client registers with a new identity at the next detection and reports within minutes.

.PARAMETER ClearCache
    Also rename the SoftwareDistribution folder (forces a full re-scan; update history in Settings is lost).

.EXAMPLE
    .\Reset-LabWsusClient.ps1 -ClearCache -WhatIf

.NOTES
    Lab: win-lab-04-06-03-bmr-recovery-and-wsus-client-repair. Static review only - not executed.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [switch]$ClearCache
)

$ErrorActionPreference = 'Stop'
$wuKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate'

if ((Get-Service wuauserv).StartType -eq 'Disabled' -and $PSCmdlet.ShouldProcess('wuauserv', 'Set startup type Manual')) {
    Set-Service -Name wuauserv -StartupType Manual
}
if ($PSCmdlet.ShouldProcess('wuauserv, BITS', 'Stop services')) {
    Stop-Service -Name wuauserv, BITS -Force
}
foreach ($v in 'SusClientId', 'SusClientIdValidation', 'PingID', 'AccountDomainSid') {
    if ((Get-ItemProperty -Path $wuKey -Name $v -ErrorAction SilentlyContinue) -and
        $PSCmdlet.ShouldProcess("$wuKey\$v", 'Delete value')) {
        Remove-ItemProperty -Path $wuKey -Name $v
    }
}
if ($ClearCache) {
    $sd = Join-Path $env:SystemRoot 'SoftwareDistribution'
    if ((Test-Path $sd) -and $PSCmdlet.ShouldProcess($sd, 'Rename to SoftwareDistribution.old')) {
        $old = "$sd.old"
        if (Test-Path $old) { Remove-Item -Path $old -Recurse -Force }
        Rename-Item -Path $sd -NewName 'SoftwareDistribution.old'
    }
}
if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Start services, gpupdate, start scan')) {
    Start-Service -Name BITS, wuauserv
    & gpupdate.exe /target:computer /force | Out-Null
    & UsoClient.exe StartScan
}
(Get-ItemProperty -Path $wuKey -ErrorAction SilentlyContinue).SusClientId
