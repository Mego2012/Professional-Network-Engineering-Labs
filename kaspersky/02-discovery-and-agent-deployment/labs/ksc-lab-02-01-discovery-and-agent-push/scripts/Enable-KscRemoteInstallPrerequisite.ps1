<#
.SYNOPSIS
    Opens the inbound firewall paths a KSC push installation needs on ONE Windows client,
    scoped to the Administration Server address only.

.DESCRIPTION
    For production use a GPO (see the module README). This script is for a single lab client
    or a one-off device. It creates rules in the group "KSC Remote Install Prerequisites":
      * TCP 445 (SMB) from the Administration Server        - ADMIN$ package copy
      * TCP 135 (RPC endpoint mapper) from the server        - Service Control Manager
      * Dynamic RPC (RPC) for services.exe from the server  - create/start the setup service
      * UDP 15000 from the server (optional, -IncludeAgentUdp) - server-initiated "synchronize now"
    It also verifies that the ADMIN$ share exists and that the given domain group is a member
    of the local Administrators group (adds it only with -AddInstallerGroup).
    It does NOT change LocalAccountTokenFilterPolicy: use a domain account for remote
    installation instead of weakening UAC remote restrictions.
    Supports -WhatIf / -Confirm.

.PARAMETER AdministrationServer
    IP address(es) of the Administration Server (and distribution points that push packages).

.PARAMETER InstallerGroup
    Domain group whose members run remote installation tasks.

.PARAMETER AddInstallerGroup
    Add InstallerGroup to the local Administrators group if it is missing.

.PARAMETER IncludeAgentUdp
    Also allow the Network Agent UDP port from the server (verify the port in the KSC help).

.PARAMETER AgentUdpPort
    Network Agent UDP port (default 15000).

.EXAMPLE
    .\Enable-KscRemoteInstallPrerequisite.ps1 -WhatIf

.EXAMPLE
    .\Enable-KscRemoteInstallPrerequisite.ps1 -AdministrationServer 10.0.100.20 -AddInstallerGroup -IncludeAgentUdp

.NOTES
    Lab: ksc-lab-02-01-discovery-and-agent-push. Validation status: static review.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string[]]$AdministrationServer = @('10.0.100.20'),
    [string]$InstallerGroup = 'CORP\GG-KSC-Installers',
    [switch]$AddInstallerGroup,
    [switch]$IncludeAgentUdp,
    [ValidateRange(1, 65535)]
    [int]$AgentUdpPort = 15000
)

#Requires -RunAsAdministrator
$ErrorActionPreference = 'Stop'
$group = 'KSC Remote Install Prerequisites'

$rules = @(
    @{ Name = 'KSC push - SMB (TCP 445)'; Protocol = 'TCP'; LocalPort = '445'; Program = 'System' }
    @{ Name = 'KSC push - RPC endpoint mapper (TCP 135)'; Protocol = 'TCP'; LocalPort = 'RPCEPMap'; Program = '%SystemRoot%\system32\svchost.exe' }
    @{ Name = 'KSC push - Service Control Manager (dynamic RPC)'; Protocol = 'TCP'; LocalPort = 'RPC'; Program = '%SystemRoot%\system32\services.exe' }
)
if ($IncludeAgentUdp) {
    $rules += @{ Name = "KSC - Network Agent UDP $AgentUdpPort"; Protocol = 'UDP'; LocalPort = "$AgentUdpPort"; Program = 'Any' }
}

foreach ($r in $rules) {
    if (Get-NetFirewallRule -DisplayName $r.Name -ErrorAction SilentlyContinue) {
        if ($PSCmdlet.ShouldProcess($r.Name, 'Replace existing rule')) {
            Remove-NetFirewallRule -DisplayName $r.Name
        }
    }
    if ($PSCmdlet.ShouldProcess($r.Name, "Allow inbound $($r.Protocol) $($r.LocalPort) from $($AdministrationServer -join ',')")) {
        $params = @{
            DisplayName   = $r.Name
            Group         = $group
            Direction     = 'Inbound'
            Action        = 'Allow'
            Protocol      = $r.Protocol
            LocalPort     = $r.LocalPort
            RemoteAddress = $AdministrationServer
            Profile       = 'Domain'
        }
        if ($r.Program -ne 'Any') { $params.Program = $r.Program }
        New-NetFirewallRule @params | Out-Null
        Write-Output "Created firewall rule: $($r.Name)"
    }
}

# ADMIN$ share
$admin = Get-SmbShare -Special $true -ErrorAction SilentlyContinue | Where-Object Name -EQ 'ADMIN$'
if ($admin) { Write-Output "ADMIN`$ share present: $($admin.Path)" }
else {
    Write-Warning 'ADMIN$ share missing. Check HKLM\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters AutoShareWks and restart the Server service.'
}

# Local Administrators membership
$sid = [System.Security.Principal.SecurityIdentifier]::new('S-1-5-32-544')
$adminGroup = (Get-LocalGroup -SID $sid).Name
$members = Get-LocalGroupMember -SID $sid | ForEach-Object Name
if ($members -contains $InstallerGroup) {
    Write-Output "$InstallerGroup is a member of local group $adminGroup."
}
elseif ($AddInstallerGroup) {
    if ($PSCmdlet.ShouldProcess($adminGroup, "Add member $InstallerGroup")) {
        Add-LocalGroupMember -SID $sid -Member $InstallerGroup
        Write-Output "Added $InstallerGroup to $adminGroup."
    }
}
else {
    Write-Warning "$InstallerGroup is not in $adminGroup. Use the Restricted Groups / Local Users and Groups GPO or -AddInstallerGroup."
}
