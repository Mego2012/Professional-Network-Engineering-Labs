<#
.SYNOPSIS
    Creates a dedicated GPO that delivers the KSC Administration Server firewall rules, for
    environments where a baseline GPO disables local firewall rule merging.

.DESCRIPTION
    Fix for TS-KSC-001. Rules are written directly into the GPO with
    New-NetFirewallRule -PolicyStore '<domain>\<GPO name>', linked to the OU that contains the
    Administration Server, and security-filtered by the normal link (keep the OU small or
    add WMI/security filtering so only KSC servers receive the rules).
    Supports -WhatIf / -Confirm. Verify ports against "Ports used by Kaspersky Security
    Center" for your version.

.PARAMETER GpoName
    Name of the GPO to create/update.

.PARAMETER TargetOu
    OU containing the Administration Server(s).

.PARAMETER AgentSubnet
    Remote addresses of managed devices.

.PARAMETER ConsoleSubnet
    Remote addresses of administrator workstations.

.EXAMPLE
    .\Add-KscFirewallRuleToGpo.ps1 -WhatIf

.NOTES
    Ticket: TS-KSC-001. Validation status: static review.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$GpoName = 'SEC - KSC Administration Server Firewall',
    [string]$TargetOu = 'OU=KSC,OU=Servers,DC=corp,DC=example,DC=com',
    [string[]]$AgentSubnet = @('10.0.10.0/24', '10.0.100.0/24'),
    [string[]]$ConsoleSubnet = @('10.0.100.0/24')
)

#Requires -Modules GroupPolicy, NetSecurity, ActiveDirectory
$ErrorActionPreference = 'Stop'

$domain = (Get-ADDomain).DNSRoot
$gpo = Get-GPO -Name $GpoName -ErrorAction SilentlyContinue
if (-not $gpo -and $PSCmdlet.ShouldProcess($GpoName, 'Create GPO')) {
    $gpo = New-GPO -Name $GpoName -Comment 'KSC ports for Administration Servers (TS-KSC-001)'
}
$store = "$domain\$GpoName"

$rules = @(
    @{ Name = 'KSC - Network Agent TLS (TCP 13000)'; Protocol = 'TCP'; Port = 13000; Remote = $AgentSubnet }
    @{ Name = 'KSC - Device shutdown notifications (UDP 13000)'; Protocol = 'UDP'; Port = 13000; Remote = $AgentSubnet }
    @{ Name = 'KSC - Administration Console (TCP 13291)'; Protocol = 'TCP'; Port = 13291; Remote = $ConsoleSubnet }
    @{ Name = 'KSC - Web Console and Open API (TCP 13299)'; Protocol = 'TCP'; Port = 13299; Remote = $ConsoleSubnet }
    @{ Name = 'KSC - Web Console HTTPS (TCP 8080)'; Protocol = 'TCP'; Port = 8080; Remote = $ConsoleSubnet }
)

if ($gpo) {
    $existing = Get-NetFirewallRule -PolicyStore $store -ErrorAction SilentlyContinue | ForEach-Object DisplayName
    foreach ($r in $rules) {
        if ($existing -contains $r.Name) { Write-Verbose "Exists in GPO: $($r.Name)"; continue }
        if ($PSCmdlet.ShouldProcess($store, "Add rule $($r.Name)")) {
            New-NetFirewallRule -PolicyStore $store -DisplayName $r.Name -Group 'Kaspersky Security Center' `
                -Direction Inbound -Action Allow -Protocol $r.Protocol -LocalPort $r.Port `
                -RemoteAddress $r.Remote -Profile Domain | Out-Null
            Write-Output "Added to GPO: $($r.Name)"
        }
    }
    $linked = (Get-GPInheritance -Target $TargetOu).GpoLinks | Where-Object DisplayName -EQ $GpoName
    if (-not $linked -and $PSCmdlet.ShouldProcess($TargetOu, "Link GPO $GpoName")) {
        New-GPLink -Guid $gpo.Id -Target $TargetOu -LinkEnabled Yes | Out-Null
    }
}

Write-Output 'Next: on KSC01 run gpupdate /target:computer /force, then from a client: Test-NetConnection KSC01.corp.example.com -Port 13000'
