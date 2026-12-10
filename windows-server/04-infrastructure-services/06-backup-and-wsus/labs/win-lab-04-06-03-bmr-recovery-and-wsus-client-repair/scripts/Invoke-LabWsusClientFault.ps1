#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Injects the "WSUS client not reporting" faults of lab win-lab-04-06-03-bmr-recovery-and-wsus-client-repair.

.DESCRIPTION
    Run by the instructor after taking the checkpoint 'Before-Faults'. Each fault runs on a specific machine:
      HostsOverride   (CL01)       - hosts-file entry sends srv-wsus01.corp.example.com to 10.0.100.88
      ServiceDisabled (SRV-APP01)  - Windows Update service (wuauserv) stopped and disabled
      DuplicateId     (SRV-APP01)  - SusClientId set to the value given in -SusClientId (copy CL01's value),
                                     simulating a cloned VM that was not sysprepped
      AppPoolStopped  (SRV-WSUS01) - IIS application pool WsusPool stopped and AutoStart disabled
      FirewallBlock   (SRV-WSUS01) - inbound block rule for TCP 8530

.PARAMETER Fault
    HostsOverride, ServiceDisabled, DuplicateId, AppPoolStopped or FirewallBlock.

.PARAMETER SusClientId
    GUID to copy into SusClientId for DuplicateId. Read it on CL01 with
    (Get-ItemProperty HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate).SusClientId

.EXAMPLE
    .\Invoke-LabWsusClientFault.ps1 -Fault HostsOverride -WhatIf

.NOTES
    Lab: win-lab-04-06-03-bmr-recovery-and-wsus-client-repair. Reset by reverting 'Before-Faults' or by the
    fixes in the lab README. Static review only - not executed.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory)][ValidateSet('HostsOverride', 'ServiceDisabled', 'DuplicateId', 'AppPoolStopped', 'FirewallBlock')]
    [string]$Fault,
    [guid]$SusClientId
)

$ErrorActionPreference = 'Stop'
$wuKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate'

switch ($Fault) {
    'HostsOverride' {
        $hosts = Join-Path $env:SystemRoot 'System32\drivers\etc\hosts'
        if ($PSCmdlet.ShouldProcess($hosts, 'Add 10.0.100.88 srv-wsus01.corp.example.com')) {
            Add-Content -Path $hosts -Value "`r`n10.0.100.88`tsrv-wsus01.corp.example.com"
            Clear-DnsClientCache
        }
    }
    'ServiceDisabled' {
        if ($PSCmdlet.ShouldProcess('wuauserv', 'Stop and disable')) {
            Stop-Service -Name wuauserv -Force
            Set-Service -Name wuauserv -StartupType Disabled
        }
    }
    'DuplicateId' {
        if (-not $SusClientId) { throw 'Specify -SusClientId (the SusClientId of CL01).' }
        if ($PSCmdlet.ShouldProcess($wuKey, "Set SusClientId to $SusClientId")) {
            Stop-Service -Name wuauserv -Force
            Set-ItemProperty -Path $wuKey -Name SusClientId -Value $SusClientId.ToString()
            Start-Service -Name wuauserv
        }
    }
    'AppPoolStopped' {
        Import-Module WebAdministration
        if ($PSCmdlet.ShouldProcess('WsusPool', 'Stop and disable AutoStart')) {
            Set-ItemProperty -Path IIS:\AppPools\WsusPool -Name autoStart -Value $false
            Stop-WebAppPool -Name WsusPool
        }
    }
    'FirewallBlock' {
        if ($PSCmdlet.ShouldProcess('TCP 8530', 'Add inbound block rule')) {
            New-NetFirewallRule -DisplayName 'Legacy web block 8530' -Direction Inbound -Protocol TCP -LocalPort 8530 `
                -Action Block -Profile Any | Out-Null
        }
    }
}
Write-Output "Fault '$Fault' applied on $env:COMPUTERNAME."
