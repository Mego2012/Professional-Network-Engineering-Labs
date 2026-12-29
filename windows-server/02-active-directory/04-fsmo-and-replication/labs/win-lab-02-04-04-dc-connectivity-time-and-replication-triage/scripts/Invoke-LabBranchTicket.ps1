#Requires -RunAsAdministrator
<#
.SYNOPSIS
    ANSWER KEY - injects the five branch tickets of win-lab-02-04-04. Run on BR1-DC01 as a Domain Admin.
.DESCRIPTION
    T1 BR1-CL01 DNS client set to 192.0.2.53 (unreachable documentation address) - DC locator fails
    T2 BR1-DC01 time source set to a manual peer (time.example.com) instead of the domain hierarchy; clock moved +7 min
    T3 BR1-DC01 firewall blocks inbound TCP 49152-65535 from 10.0.100.0/24 (dynamic RPC) - replication error 1722
    T4 SysvolReady = 0 on BR1-DC01 - SYSVOL and NETLOGON shares withdrawn
    T5 Computer account password of BR1-CL01 reset in AD only - secure channel broken
    Supports -WhatIf. Lab domain only.
#>
[CmdletBinding(SupportsShouldProcess)]
param([Parameter(Mandatory)] [ValidateSet('T1', 'T2', 'T3', 'T4', 'T5')] [string[]] $Ticket)
$ErrorActionPreference = 'Stop'

foreach ($t in $Ticket) {
    if (-not $PSCmdlet.ShouldProcess($t, 'Inject')) { continue }
    switch ($t) {
        'T1' {
            Invoke-Command -ComputerName BR1-CL01 {
                Get-NetAdapter | Where-Object Status -eq Up | Set-DnsClientServerAddress -ServerAddresses 192.0.2.53
                Clear-DnsClientCache
            }
        }
        'T2' {
            w32tm.exe /config /manualpeerlist:time.example.com /syncfromflags:manual /update | Out-Null
            Restart-Service w32time
            Set-Date -Adjust (New-TimeSpan -Minutes 7) | Out-Null
        }
        'T3' {
            New-NetFirewallRule -Name LAB-Block-RPC-HQ -DisplayName 'Temp - block HQ high ports' -Direction Inbound -Protocol TCP `
                -LocalPort 49152-65535 -RemoteAddress 10.0.100.0/24 -Action Block | Out-Null
        }
        'T4' { Set-ItemProperty HKLM:\SYSTEM\CurrentControlSet\Services\Netlogon\Parameters -Name SysvolReady -Value 0 }
        'T5' {
            Set-ADAccountPassword -Identity 'BR1-CL01$' -Reset -NewPassword (Read-Host 'Any new lab password for the computer account' -AsSecureString)
        }
    }
    Write-Output "Injected $t"
}
