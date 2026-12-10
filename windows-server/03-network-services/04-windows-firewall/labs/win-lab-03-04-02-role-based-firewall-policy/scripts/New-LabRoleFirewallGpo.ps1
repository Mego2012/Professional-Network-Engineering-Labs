#Requires -Version 5.1
#Requires -RunAsAdministrator
#Requires -Modules GroupPolicy, ActiveDirectory, NetSecurity
<#
.SYNOPSIS
    Creates the layered, role-based firewall GPOs of lab 03-04-02 on DC01.

.DESCRIPTION
    - OUs: OU=Servers, OU=File,OU=Servers, OU=Web,OU=Servers (moves SRV-FS01/SRV-WEB01 there with -MoveComputers).
    - FW-Baseline-Servers (linked to OU=Servers): profiles on, inbound Block, outbound Allow, local rules ignored,
      dropped-packet logging 16 MB, management rules from the MGMT subnet, ICMP echo from 10.0.0.0/8.
    - FW-Role-FileServers (OU=File): SMB 445 from the user subnet and the web server.
    - FW-Role-WebServers (OU=Web): HTTP/HTTPS from any; outbound default Block with allows to DC and file server.
    Every change honours -WhatIf. Audit policy (Filtering Platform) must be set in the GPO editor (README Task 2).

.PARAMETER MgmtSubnet
    Management subnet (default 10.0.99.0/24).

.PARAMETER UserSubnet
    User subnet allowed to reach SMB (default 10.0.10.0/24).

.PARAMETER DomainController
    DC address for web-tier outbound rules (default 10.0.100.10).

.PARAMETER FileServer
    File server address (default 10.0.100.40).

.PARAMETER WebServer
    Web server address allowed to use SMB on the file server (default 10.0.100.80).

.PARAMETER MoveComputers
    Move SRV-FS01 and SRV-WEB01 into their role OUs.

.EXAMPLE
    .\New-LabRoleFirewallGpo.ps1 -MoveComputers -WhatIf

.NOTES
    Lab: win-lab-03-04-02-role-based-firewall-policy. Static review only - not executed on an emulator.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$MgmtSubnet = '10.0.99.0/24',
    [string]$UserSubnet = '10.0.10.0/24',
    [ipaddress]$DomainController = '10.0.100.10',
    [ipaddress]$FileServer = '10.0.100.40',
    [ipaddress]$WebServer = '10.0.100.80',
    [switch]$MoveComputers
)

$ErrorActionPreference = 'Stop'
$domain = (Get-ADDomain).DNSRoot
$base = (Get-ADDomain).DistinguishedName
$dc = $DomainController.IPAddressToString
$fs = $FileServer.IPAddressToString
$web = $WebServer.IPAddressToString

# 1. OUs ---------------------------------------------------------------------------------
$serversOU = "OU=Servers,$base"
$ous = @(@{ Name = 'Servers'; Path = $base }, @{ Name = 'File'; Path = $serversOU }, @{ Name = 'Web'; Path = $serversOU })
foreach ($ou in $ous) {
    $dn = "OU=$($ou.Name),$($ou.Path)"
    if (-not (Get-ADOrganizationalUnit -Filter "DistinguishedName -eq '$dn'")) {
        if ($PSCmdlet.ShouldProcess($dn, 'Create OU')) { New-ADOrganizationalUnit -Name $ou.Name -Path $ou.Path }
    }
}
if ($MoveComputers) {
    foreach ($pair in @(@('SRV-FS01', "OU=File,$serversOU"), @('SRV-WEB01', "OU=Web,$serversOU"))) {
        $c = Get-ADComputer -Identity $pair[0]
        if ($c.DistinguishedName -notlike "*$($pair[1])" -and $PSCmdlet.ShouldProcess($pair[0], "Move to $($pair[1])")) {
            Move-ADObject -Identity $c.DistinguishedName -TargetPath $pair[1]
        }
    }
}

function New-LabGpo {
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$Name, [string]$Target, [string]$Comment)
    if (-not (Get-GPO -Name $Name -ErrorAction SilentlyContinue)) {
        if ($PSCmdlet.ShouldProcess($Name, 'Create GPO')) { New-GPO -Name $Name -Comment $Comment | Out-Null }
    }
    $linked = (Get-GPInheritance -Target $Target).GpoLinks | Where-Object DisplayName -eq $Name
    if (-not $linked -and $PSCmdlet.ShouldProcess($Name, "Link to $Target")) {
        New-GPLink -Name $Name -Target $Target -LinkEnabled Yes | Out-Null
    }
}

New-LabGpo -Name 'FW-Baseline-Servers' -Target $serversOU -Comment 'Lab 03-04-02 firewall baseline for all servers'
New-LabGpo -Name 'FW-Role-FileServers' -Target "OU=File,$serversOU" -Comment 'Lab 03-04-02 file server role rules'
New-LabGpo -Name 'FW-Role-WebServers' -Target "OU=Web,$serversOU" -Comment 'Lab 03-04-02 web server role rules'

if ($WhatIfPreference) { Write-Output 'WhatIf: firewall rule content of the three GPOs not written.'; return }

# 2. Baseline ----------------------------------------------------------------------------
if ($PSCmdlet.ShouldProcess('FW-Baseline-Servers', 'Write profiles, logging and management rules')) {
    $s = Open-NetGPO -PolicyStore "$domain\FW-Baseline-Servers"
    Set-NetFirewallProfile -GPOSession $s -Profile Domain, Private, Public -Enabled True `
        -DefaultInboundAction Block -DefaultOutboundAction Allow -AllowLocalFirewallRules False `
        -AllowLocalIPsecRules False -NotifyOnListen False -LogBlocked True -LogAllowed False `
        -LogMaxSizeKilobytes 16384 -LogFileName '%systemroot%\system32\LogFiles\Firewall\pfirewall.log'
    $mgmt = @{ GPOSession = $s; Direction = 'Inbound'; Action = 'Allow'; RemoteAddress = $MgmtSubnet; Group = 'Lab Management'; Profile = 'Any' }
    New-NetFirewallRule @mgmt -DisplayName 'MGMT RDP' -Protocol TCP -LocalPort 3389 | Out-Null
    New-NetFirewallRule @mgmt -DisplayName 'MGMT WinRM HTTP/HTTPS' -Protocol TCP -LocalPort 5985, 5986 | Out-Null
    New-NetFirewallRule @mgmt -DisplayName 'MGMT Remote Event Log (RPC)' -Protocol TCP -LocalPort RPC -Service eventlog | Out-Null
    New-NetFirewallRule @mgmt -DisplayName 'MGMT RPC Endpoint Mapper' -Protocol TCP -LocalPort RPCEPMap | Out-Null
    New-NetFirewallRule -GPOSession $s -DisplayName 'ICMPv4 Echo from internal' -Group 'Lab Management' -Direction Inbound `
        -Action Allow -Protocol ICMPv4 -IcmpType 8 -RemoteAddress '10.0.0.0/8' | Out-Null
    Save-NetGPO -GPOSession $s
}

# 3. File role ---------------------------------------------------------------------------
if ($PSCmdlet.ShouldProcess('FW-Role-FileServers', 'Write SMB rule')) {
    $s = Open-NetGPO -PolicyStore "$domain\FW-Role-FileServers"
    New-NetFirewallRule -GPOSession $s -DisplayName 'FILE SMB-In' -Group 'Role File' -Direction Inbound -Action Allow `
        -Protocol TCP -LocalPort 445 -RemoteAddress $UserSubnet, $web | Out-Null
    Save-NetGPO -GPOSession $s
}

# 4. Web role ----------------------------------------------------------------------------
if ($PSCmdlet.ShouldProcess('FW-Role-WebServers', 'Write web rules and outbound default-deny')) {
    $s = Open-NetGPO -PolicyStore "$domain\FW-Role-WebServers"
    Set-NetFirewallProfile -GPOSession $s -Profile Domain, Private, Public -DefaultOutboundAction Block
    New-NetFirewallRule -GPOSession $s -DisplayName 'WEB HTTP/HTTPS-In' -Group 'Role Web' -Direction Inbound -Action Allow `
        -Protocol TCP -LocalPort 80, 443 | Out-Null
    $out = @{ GPOSession = $s; Direction = 'Outbound'; Action = 'Allow'; Group = 'Role Web Outbound' }
    New-NetFirewallRule @out -DisplayName 'WEB-OUT DNS to DC' -Protocol UDP -RemotePort 53 -RemoteAddress $dc | Out-Null
    New-NetFirewallRule @out -DisplayName 'WEB-OUT DNS/TCP to DC' -Protocol TCP -RemotePort 53 -RemoteAddress $dc | Out-Null
    New-NetFirewallRule @out -DisplayName 'WEB-OUT Kerberos to DC' -Protocol TCP -RemotePort 88, 464 -RemoteAddress $dc | Out-Null
    New-NetFirewallRule @out -DisplayName 'WEB-OUT Kerberos/UDP to DC' -Protocol UDP -RemotePort 88, 464, 123 -RemoteAddress $dc | Out-Null
    New-NetFirewallRule @out -DisplayName 'WEB-OUT LDAP to DC' -Protocol TCP -RemotePort 389, 636, 3268 -RemoteAddress $dc | Out-Null
    New-NetFirewallRule @out -DisplayName 'WEB-OUT LDAP/UDP to DC' -Protocol UDP -RemotePort 389 -RemoteAddress $dc | Out-Null
    New-NetFirewallRule @out -DisplayName 'WEB-OUT RPC to DC' -Protocol TCP -RemotePort 135, 49152-65535 -RemoteAddress $dc | Out-Null
    New-NetFirewallRule @out -DisplayName 'WEB-OUT SMB to DC' -Protocol TCP -RemotePort 445 -RemoteAddress $dc | Out-Null
    New-NetFirewallRule @out -DisplayName 'WEB-OUT SMB to file server' -Protocol TCP -RemotePort 445 -RemoteAddress $fs | Out-Null
    Save-NetGPO -GPOSession $s
}

Write-Warning 'Set Advanced Audit Policy > Object Access > Filtering Platform Connection / Packet Drop = Failure in FW-Baseline-Servers.'
Get-GPInheritance -Target "OU=Web,$serversOU" | Select-Object -ExpandProperty InheritedGpoLinks | Format-Table DisplayName, Target, Order
