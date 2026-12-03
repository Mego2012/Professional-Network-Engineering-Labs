<#
.SYNOPSIS
    Adds scoped inbound firewall rules for Veeam managed servers to a Group Policy object (TS-VBR-006 fix).

.DESCRIPTION
    Run on a domain-joined admin host with the GroupPolicy and NetSecurity modules (RSAT), as a user who may
    edit the GPO. The script:
      1. Creates the GPO (default GPO-Veeam-Managed-Servers) if it does not exist.
      2. Adds two inbound allow rules to the GPO policy store:
           VBR-Control-In    TCP 6160, 6162, 6163 from the backup servers only
           VBR-DataMover-In  TCP 2500-3300 from the backup infrastructure subnets
      3. Optionally links the GPO to -TargetOu.
    The baseline setting "Apply local firewall rules: No" can stay in place - that is good hardening - as
    long as every required port is defined in Group Policy. Confirm the port list in "Used Ports" for your
    VBR version and add rules for other roles (repositories, WAN accelerators, agents) as needed.

.PARAMETER GpoName
    Name of the GPO that receives the rules.

.PARAMETER Domain
    AD DNS domain that hosts the GPO (default corp.example.com).

.PARAMETER BackupServer
    Addresses of the backup servers (default 10.0.100.40, 10.1.100.40).

.PARAMETER DataSubnet
    Subnets of proxies/repositories that open data mover connections (default 10.0.100.0/24, 10.1.100.0/24).

.PARAMETER TargetOu
    OU to link the GPO to (optional).

.EXAMPLE
    .\Set-VeeamGpoFirewallRules.ps1 -WhatIf

.EXAMPLE
    .\Set-VeeamGpoFirewallRules.ps1 -TargetOu 'OU=Veeam-Managed,OU=Servers-Hardened,DC=corp,DC=example,DC=com'

.NOTES
    Ticket: TS-VBR-006. Validation status: static review.
    Veeam PowerShell reference: https://helpcenter.veeam.com/docs/vbr/powershell/
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$GpoName = 'GPO-Veeam-Managed-Servers',

    [string]$Domain = 'corp.example.com',

    [string[]]$BackupServer = @('10.0.100.40', '10.1.100.40'),

    [string[]]$DataSubnet = @('10.0.100.0/24', '10.1.100.0/24'),

    [string]$TargetOu
)

$ErrorActionPreference = 'Stop'
Import-Module GroupPolicy
Import-Module NetSecurity

if (-not (Get-GPO -Name $GpoName -ErrorAction SilentlyContinue)) {
    if ($PSCmdlet.ShouldProcess($GpoName, 'Create GPO')) {
        New-GPO -Name $GpoName -Comment 'Inbound firewall rules for Veeam managed servers (TS-VBR-006)' | Out-Null
    }
}

$store = "$Domain\$GpoName"
$rules = @(
    @{ Name = 'VBR-Control-In'; DisplayName = 'Veeam control (Installer, Data Mover, Hyper-V Integration)';
       LocalPort = @('6160', '6162', '6163'); RemoteAddress = $BackupServer },
    @{ Name = 'VBR-DataMover-In'; DisplayName = 'Veeam data mover transfer channels';
       LocalPort = @('2500-3300'); RemoteAddress = $DataSubnet }
)

foreach ($r in $rules) {
    $existing = Get-NetFirewallRule -PolicyStore $store -Name $r.Name -ErrorAction SilentlyContinue
    if ($existing) {
        Write-Verbose "$($r.Name) already exists in $store."
        continue
    }
    if ($PSCmdlet.ShouldProcess($store, "Add rule $($r.Name) TCP $($r.LocalPort -join ',') from $($r.RemoteAddress -join ',')")) {
        New-NetFirewallRule -PolicyStore $store -Name $r.Name -DisplayName $r.DisplayName -Direction Inbound `
            -Action Allow -Protocol TCP -LocalPort $r.LocalPort -RemoteAddress $r.RemoteAddress -Profile Domain | Out-Null
    }
}

if ($TargetOu -and $PSCmdlet.ShouldProcess($TargetOu, "Link $GpoName")) {
    New-GPLink -Name $GpoName -Target $TargetOu -LinkEnabled Yes -ErrorAction SilentlyContinue | Out-Null
}

Get-NetFirewallRule -PolicyStore $store | Select-Object Name, DisplayName, Enabled, Action
