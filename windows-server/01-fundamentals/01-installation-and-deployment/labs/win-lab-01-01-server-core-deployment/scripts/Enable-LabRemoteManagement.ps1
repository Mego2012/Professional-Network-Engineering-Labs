<#
.SYNOPSIS
    Enables remote management on a lab server, or prepares a management host to reach it.

.DESCRIPTION
    Implements Task 3 of lab win-lab-01-01-server-core-deployment.

    -Role Target (run on SRV01, the Server Core node):
        * Enables PowerShell remoting (WinRM service, HTTP listener, firewall rules).
        * Enables the Remote Event Log Management and Windows Defender Firewall
          Remote Management rule groups so MMC/WAC tools work remotely.
        * Optionally enables Remote Desktop.

    -Role Manager (run on MGMT01, the Desktop Experience / WAC host):
        * Adds the target name(s) to the WinRM TrustedHosts list. This is only needed
          in a WORKGROUP lab, where Kerberos cannot authenticate the target. In a
          domain, use Kerberos and leave TrustedHosts empty.

.PARAMETER Role
    'Target' to configure the managed server, 'Manager' to configure the admin host.

.PARAMETER TrustedHost
    Host names or IPs to append to TrustedHosts (Manager role only).

.PARAMETER EnableRemoteDesktop
    Also enable RDP and its firewall group (Target role only).

.EXAMPLE
    .\Enable-LabRemoteManagement.ps1 -Role Target -WhatIf

.EXAMPLE
    .\Enable-LabRemoteManagement.ps1 -Role Manager -TrustedHost SRV01, 10.0.100.20

.NOTES
    Lab: win-lab-01-01-server-core-deployment. Validation status: static review.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateSet('Target', 'Manager')]
    [string]$Role,

    [ValidateNotNullOrEmpty()]
    [string[]]$TrustedHost = @('SRV01', '10.0.100.20'),

    [switch]$EnableRemoteDesktop
)

$ErrorActionPreference = 'Stop'

if ($Role -eq 'Target') {
    if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Enable PowerShell remoting (WinRM)')) {
        # -SkipNetworkProfileCheck lets the command succeed on Public; the Public rule stays
        # limited to LocalSubnet, which is exactly Fault A in the lab.
        Enable-PSRemoting -Force -SkipNetworkProfileCheck | Out-Null
    }
    foreach ($group in 'Remote Event Log Management', 'Windows Defender Firewall Remote Management', 'File and Printer Sharing') {
        if ($PSCmdlet.ShouldProcess($group, 'Enable firewall rule group')) {
            Enable-NetFirewallRule -DisplayGroup $group
        }
    }
    if ($EnableRemoteDesktop -and $PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Enable Remote Desktop')) {
        Set-ItemProperty -Path 'HKLM:\System\CurrentControlSet\Control\Terminal Server' -Name fDenyTSConnections -Value 0
        Enable-NetFirewallRule -DisplayGroup 'Remote Desktop'
    }
    Get-Service -Name WinRM | Select-Object Name, Status, StartType
}
else {
    $existing = (Get-Item -Path WSMan:\localhost\Client\TrustedHosts).Value
    $wanted = @($existing -split ',' | Where-Object { $_ }) + $TrustedHost | Select-Object -Unique
    $newValue = $wanted -join ','
    if ($newValue -ne $existing -and $PSCmdlet.ShouldProcess('WSMan:\localhost\Client\TrustedHosts', "Set to '$newValue'")) {
        Set-Item -Path WSMan:\localhost\Client\TrustedHosts -Value $newValue -Force
    }
    Get-Item -Path WSMan:\localhost\Client\TrustedHosts | Select-Object Name, Value
}
