#Requires -Version 5.1
<#
.SYNOPSIS
    Read-only firewall evidence collector for lab 03-04-03.

.DESCRIPTION
    -Matrix (run on CL01) tests the application paths with Test-NetConnection.
    Without -Matrix (run elevated on a server) it reports, from the ActiveStore (effective policy):
    the connection profile, per-profile defaults and logging, every rule that matches -Port with its
    action, scope, profile and source store, connection security rules, IPsec main-mode SAs, and recent
    firewall rule-change events (2004/2005/2006) plus WFP drop/block audit counts (5152/5157).

.PARAMETER Port
    Local TCP port to examine on a server (default 445).

.PARAMETER Matrix
    Run the client-side reachability matrix instead.

.EXAMPLE
    .\Get-FirewallHuntDiagnostics.ps1 -Matrix

.EXAMPLE
    .\Get-FirewallHuntDiagnostics.ps1 -Port 8080

.NOTES
    Lab: win-lab-03-04-03-firewall-outage-hunt. Static review only - not executed on an emulator.
#>
[CmdletBinding()]
param(
    [ValidateRange(1, 65535)]
    [int]$Port = 445,
    [switch]$Matrix
)

if ($Matrix) {
    $tests = @(@('srv-web01.corp.example.com', 8080), @('srv-fs01.corp.example.com', 445), @('dc01.corp.example.com', 445))
    foreach ($t in $tests) {
        $r = Test-NetConnection -ComputerName $t[0] -Port $t[1] -WarningAction SilentlyContinue
        [pscustomobject]@{ Target = $t[0]; Port = $t[1]; Ping = $r.PingSucceeded; Tcp = $r.TcpTestSucceeded; Address = $r.RemoteAddress }
    }
    return
}

Write-Output '== Connection profile'
Get-NetConnectionProfile | Format-Table InterfaceAlias, Name, NetworkCategory, IPv4Connectivity -AutoSize

Write-Output '== Effective profile settings (ActiveStore)'
Get-NetFirewallProfile -PolicyStore ActiveStore |
    Format-Table Name, Enabled, DefaultInboundAction, DefaultOutboundAction, LogBlocked, LogFileName -AutoSize

Write-Output "== Effective rules that match TCP $Port"
Get-NetFirewallPortFilter -PolicyStore ActiveStore |
    Where-Object { $_.Protocol -eq 'TCP' -and ($_.LocalPort -contains "$Port" -or $_.RemotePort -contains "$Port") } |
    Get-NetFirewallRule | Where-Object Enabled -eq 'True' | ForEach-Object {
        $addr = $_ | Get-NetFirewallAddressFilter
        [pscustomobject]@{
            DisplayName   = $_.DisplayName
            Direction     = $_.Direction
            Action        = $_.Action
            Profile       = $_.Profile
            RemoteAddress = ($addr.RemoteAddress -join ',')
            Source        = $_.PolicyStoreSource
        }
    } | Format-Table -AutoSize

Write-Output '== Connection security rules (ActiveStore) and main-mode SAs'
Get-NetIPsecRule -PolicyStore ActiveStore -ErrorAction SilentlyContinue |
    Format-Table DisplayName, InboundSecurity, OutboundSecurity, Profile, PolicyStoreSource -AutoSize
Get-NetIPsecMainModeSA -ErrorAction SilentlyContinue | Format-Table LocalEndpoint, RemoteEndpoint -AutoSize

Write-Output '== Recent firewall rule changes (last 24 h)'
Get-WinEvent -FilterHashtable @{
    LogName = 'Microsoft-Windows-Windows Firewall With Advanced Security/Firewall'; Id = 2004, 2005, 2006, 2097, 2099
    StartTime = (Get-Date).AddDays(-1)
} -MaxEvents 20 -ErrorAction SilentlyContinue | Format-Table TimeCreated, Id, Message -Wrap

foreach ($id in 5152, 5157) {
    $n = @(Get-WinEvent -FilterHashtable @{ LogName = 'Security'; Id = $id; StartTime = (Get-Date).AddHours(-1) } -ErrorAction SilentlyContinue).Count
    Write-Output "Security event $id in the last hour: $n"
}
