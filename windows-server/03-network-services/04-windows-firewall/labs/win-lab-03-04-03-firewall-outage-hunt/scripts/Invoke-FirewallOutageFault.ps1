#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Injects the six faults of lab 03-04-03 (ANSWER KEY - instructor use only).

.DESCRIPTION
    Each fault belongs to one machine; only faults for the local computer are applied:
      1 SRV-WEB01 DNS client points to 192.0.2.53 -> NLA cannot reach the domain -> Public profile.
      2 SRV-WEB01 'HUNT WEB App 8080-In' re-scoped to 10.0.100.128/25 (typo for /24).
      3 DC01      GPO SEC-Hardening-Servers with an explicit block of TCP 445 from 10.0.100.0/24 (block beats allow).
      4 SRV-FS01  connection security rule requiring inbound IPsec on TCP 445; no client has a matching rule.
      5 SRV-WEB01 local DefaultOutboundAction Block on all profiles (baseline GPO leaves outbound not configured).
      6 DC01      FW-Hunt-Baseline switched to LogBlocked False (evidence gone).
    Recovery is by checkpoint revert or by fixing each fault as described in the README.

.PARAMETER Fault
    Fault number 1-6, or All (default) for every fault that belongs to this computer.

.EXAMPLE
    .\Invoke-FirewallOutageFault.ps1 -Fault All -WhatIf

.NOTES
    Lab: win-lab-03-04-03-firewall-outage-hunt. Static review only - not executed on an emulator.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateSet('1', '2', '3', '4', '5', '6', 'All')]
    [string]$Fault = 'All'
)

$ErrorActionPreference = 'Stop'
$owner = @{ '1' = 'SRV-WEB01'; '2' = 'SRV-WEB01'; '3' = 'DC01'; '4' = 'SRV-FS01'; '5' = 'SRV-WEB01'; '6' = 'DC01' }
$list = if ($Fault -eq 'All') { $owner.Keys | Sort-Object } else { @($Fault) }

foreach ($f in $list) {
    if ($owner[$f] -ne $env:COMPUTERNAME) { Write-Verbose "Fault $f belongs to $($owner[$f]) - skipped"; continue }
    switch ($f) {
        '1' {
            $nic = Get-NetAdapter | Where-Object Status -eq 'Up' | Select-Object -First 1
            if ($PSCmdlet.ShouldProcess($nic.Name, 'Fault 1: DNS server 192.0.2.53, restart NLA')) {
                Set-DnsClientServerAddress -InterfaceIndex $nic.ifIndex -ServerAddresses 192.0.2.53
                Clear-DnsClientCache
                Restart-Service -Name NlaSvc -Force
            }
        }
        '2' {
            if ($PSCmdlet.ShouldProcess('HUNT WEB App 8080-In', 'Fault 2: RemoteAddress 10.0.100.128/25')) {
                Set-NetFirewallRule -DisplayName 'HUNT WEB App 8080-In' -RemoteAddress 10.0.100.128/25
            }
        }
        '3' {
            Import-Module ActiveDirectory, GroupPolicy
            $domain = (Get-ADDomain).DNSRoot
            $ou = "OU=Servers,$((Get-ADDomain).DistinguishedName)"
            if ($PSCmdlet.ShouldProcess('SEC-Hardening-Servers', 'Fault 3: GPO with explicit SMB block')) {
                if (-not (Get-GPO -Name 'SEC-Hardening-Servers' -ErrorAction SilentlyContinue)) {
                    New-GPO -Name 'SEC-Hardening-Servers' -Comment 'Disable legacy file sharing on servers' |
                        New-GPLink -Target $ou -LinkEnabled Yes | Out-Null
                }
                $s = Open-NetGPO -PolicyStore "$domain\SEC-Hardening-Servers"
                New-NetFirewallRule -GPOSession $s -DisplayName 'HARDEN Block legacy SMB-In' -Direction Inbound -Action Block `
                    -Protocol TCP -LocalPort 445 -RemoteAddress 10.0.100.0/24 | Out-Null
                Save-NetGPO -GPOSession $s
            }
        }
        '4' {
            if ($PSCmdlet.ShouldProcess('HUNT Require IPsec SMB', 'Fault 4: connection security rule Require inbound')) {
                New-NetIPsecRule -DisplayName 'HUNT Require IPsec SMB' -InboundSecurity Require -OutboundSecurity Request `
                    -Protocol TCP -LocalPort 445 -Profile Domain, Private | Out-Null
            }
        }
        '5' {
            if ($PSCmdlet.ShouldProcess('Local firewall profiles', 'Fault 5: DefaultOutboundAction Block')) {
                Set-NetFirewallProfile -Profile Domain, Private, Public -DefaultOutboundAction Block
            }
        }
        '6' {
            Import-Module ActiveDirectory, GroupPolicy
            $domain = (Get-ADDomain).DNSRoot
            if ($PSCmdlet.ShouldProcess('FW-Hunt-Baseline', 'Fault 6: LogBlocked False')) {
                $s = Open-NetGPO -PolicyStore "$domain\FW-Hunt-Baseline"
                Set-NetFirewallProfile -GPOSession $s -Profile Domain, Private, Public -LogBlocked False
                Save-NetGPO -GPOSession $s
            }
        }
    }
}
Write-Output 'Faults applied for this computer. On DC01-side faults run gpupdate /force on the servers (or wait).'
