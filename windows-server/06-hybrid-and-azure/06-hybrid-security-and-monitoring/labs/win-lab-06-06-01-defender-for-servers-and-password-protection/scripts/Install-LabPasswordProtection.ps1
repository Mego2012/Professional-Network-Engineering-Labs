#Requires -RunAsAdministrator
<#
.SYNOPSIS
    win-lab-06-06-01 / 06-06-03 - installs and registers Microsoft Entra Password Protection and reports its health.
.DESCRIPTION
    -Part Proxy   (PROXY01): installs the proxy, registers proxy and forest (interactive sign-in, prompts for MFA),
                             optionally pins the RPC port and opens it in the firewall.
    -Part DcAgent (each DC) : installs the DC agent MSI without restarting - plan the DC reboot yourself.
    -Part Status  (any DC)  : lists proxies/agents, runs the health tests, shows the latest DC agent Admin events.
    Installer paths default to C:\Install. Supports -WhatIf.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)] [ValidateSet('Proxy', 'DcAgent', 'Status')] [string] $Part,
    [string] $InstallDir = 'C:\Install',
    [string] $AdminUpn,
    [int] $StaticRpcPort = 0
)
$ErrorActionPreference = 'Stop'

switch ($Part) {
    'Proxy' {
        if (-not $AdminUpn) { throw '-AdminUpn is required (an Entra Global Administrator, e.g. admin@corp.example.com).' }
        if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Install and register the proxy')) {
            Start-Process "$InstallDir\AzureADPasswordProtectionProxySetup.exe" -ArgumentList '/quiet' -Wait
            Import-Module AzureADPasswordProtection
            Register-AzureADPasswordProtectionProxy -AccountUpn $AdminUpn
            Register-AzureADPasswordProtectionForest -AccountUpn $AdminUpn
            if ($StaticRpcPort -gt 0) {
                Set-AzureADPasswordProtectionProxyConfiguration -StaticRPCPort $StaticRpcPort
                Restart-Service AzureADPasswordProtectionProxy
                New-NetFirewallRule -Name LAB-PwdProtProxy-RPC -DisplayName 'Password Protection proxy RPC' -Direction Inbound `
                    -Protocol TCP -LocalPort $StaticRpcPort -RemoteAddress 10.0.100.0/24 -Action Allow | Out-Null
            }
            Get-AzureADPasswordProtectionProxyConfiguration
        }
    }
    'DcAgent' {
        if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Install DC agent (reboot required afterwards)')) {
            $msi = Join-Path $InstallDir 'AzureADPasswordProtectionDCAgentSetup.msi'
            Start-Process msiexec.exe -ArgumentList "/i `"$msi`" /quiet /qn /norestart" -Wait
            Write-Output 'Installed - restart this DC in a maintenance window to load the password filter.'
        }
    }
    'Status' {
        Import-Module AzureADPasswordProtection
        Get-AzureADPasswordProtectionProxy | Select-Object ServerFQDN, SoftwareVersion, HeartbeatUTC
        Get-AzureADPasswordProtectionDCAgent | Select-Object ServerFQDN, SoftwareVersion, PasswordPolicyDateUTC, HeartbeatUTC
        Test-AzureADPasswordProtectionDCAgentHealth -TestAll
        Get-WinEvent -LogName 'Microsoft-AzureADPasswordProtection-DCAgent/Admin' -MaxEvents 10 -ErrorAction SilentlyContinue |
            Select-Object TimeCreated, Id, Message
    }
}
