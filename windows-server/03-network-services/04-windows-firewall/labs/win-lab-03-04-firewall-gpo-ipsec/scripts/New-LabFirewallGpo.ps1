#Requires -Version 5.1
#Requires -RunAsAdministrator
#Requires -Modules GroupPolicy, ActiveDirectory, NetSecurity
<#
.SYNOPSIS
    Builds the firewall and IPsec GPOs for lab win-lab-03-04-firewall-gpo-ipsec.

.DESCRIPTION
    Creates the APP-Clients group and two GPOs, edits each GPO in a single
    NetGPO session and links them:
      SEC-Firewall-AppServers  - profile baseline, management rules, application rule that
                                 requires authenticated + encrypted traffic from APP-Clients
                                 computers, ESP AES-256/SHA-256 quick mode set, Require-inbound
                                 connection security rule, DC exemption.
      SEC-Firewall-Workstations - logging, Request/Request connection security rule to the app
                                 server, DC exemption.

.PARAMETER AppServerOU
    DN of the OU containing SRV-APP01.

.PARAMETER WorkstationOU
    DN of the OU containing the workstations.

.PARAMETER AppServerAddress
    IPv4 address of SRV-APP01.

.PARAMETER AppPort
    Application TCP port.

.PARAMETER DomainController
    DC addresses exempted from IPsec.

.PARAMETER ManagementSubnet
    Subnet allowed to use RDP and WinRM on the app servers.

.EXAMPLE
    .\New-LabFirewallGpo.ps1 -AppServerOU 'OU=App Servers,DC=corp,DC=example,DC=com' -WorkstationOU 'OU=Workstations,DC=corp,DC=example,DC=com' -WhatIf

.NOTES
    Lab: win-lab-03-04-firewall-gpo-ipsec. Static review only.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][ValidatePattern('^OU=.+,DC=.+$')][string]$AppServerOU,
    [Parameter(Mandatory)][ValidatePattern('^OU=.+,DC=.+$')][string]$WorkstationOU,
    [ipaddress]$AppServerAddress = '10.0.100.45',
    [ValidateRange(1, 65535)][int]$AppPort = 8443,
    [ipaddress[]]$DomainController = @('10.0.100.10'),
    [ValidatePattern('^\d{1,3}(\.\d{1,3}){3}/\d{1,2}$')][string]$ManagementSubnet = '10.0.100.0/24'
)

$ErrorActionPreference = 'Stop'
$domain = (Get-ADDomain).DNSRoot
$dcList = $DomainController | ForEach-Object IPAddressToString
$logFile = '%systemroot%\system32\LogFiles\Firewall\pfirewall.log'

function New-LabGpoIfMissing {
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$Name, [string]$Target, [string]$Comment)
    if (-not (Get-GPO -Name $Name -ErrorAction SilentlyContinue)) {
        if ($PSCmdlet.ShouldProcess($Name, 'Create GPO')) { New-GPO -Name $Name -Comment $Comment | Out-Null }
    }
    $links = (Get-GPInheritance -Target $Target).GpoLinks | Where-Object DisplayName -eq $Name
    if (-not $links -and $PSCmdlet.ShouldProcess($Target, "Link $Name")) {
        New-GPLink -Name $Name -Target $Target -LinkEnabled Yes | Out-Null
    }
}

# Authorized computers group
if (-not (Get-ADGroup -Filter "Name -eq 'APP-Clients'")) {
    if ($PSCmdlet.ShouldProcess('APP-Clients', 'Create computer authorization group')) {
        New-ADGroup -Name 'APP-Clients' -GroupScope Global -GroupCategory Security `
            -Description 'Computers allowed to reach the finance app on SRV-APP01'
    }
}
$sid = if ($WhatIfPreference) { 'S-1-5-21-0-0-0-0' } else { (Get-ADGroup -Identity 'APP-Clients').SID.Value }
$remoteMachineSddl = "O:LSD:(A;;CC;;;$sid)"

New-LabGpoIfMissing -Name 'SEC-Firewall-AppServers' -Target $AppServerOU -Comment 'Lab 03-04 firewall + IPsec for app servers'
New-LabGpoIfMissing -Name 'SEC-Firewall-Workstations' -Target $WorkstationOU -Comment 'Lab 03-04 IPsec request rule for clients'

# ---- App server GPO ----
if ($PSCmdlet.ShouldProcess('SEC-Firewall-AppServers', 'Write profile baseline, firewall and IPsec rules')) {
    $s = Open-NetGPO -PolicyStore "$domain\SEC-Firewall-AppServers"
    Set-NetFirewallProfile -GPOSession $s -Profile Domain, Private, Public -Enabled True `
        -DefaultInboundAction Block -DefaultOutboundAction Allow -AllowLocalFirewallRules False -AllowLocalIPsecRules False
    Set-NetFirewallProfile -GPOSession $s -Profile Domain -LogBlocked True -LogAllowed False `
        -LogFileName $logFile -LogMaxSizeKilobytes 16384

    New-NetFirewallRule -GPOSession $s -DisplayName 'MGMT RDP from management subnet' -Group 'Lab Management' `
        -Direction Inbound -Protocol TCP -LocalPort 3389 -RemoteAddress $ManagementSubnet -Profile Domain -Action Allow | Out-Null
    New-NetFirewallRule -GPOSession $s -DisplayName 'MGMT WinRM HTTP from management subnet' -Group 'Lab Management' `
        -Direction Inbound -Protocol TCP -LocalPort 5985 -RemoteAddress $ManagementSubnet -Profile Domain -Action Allow | Out-Null

    New-NetFirewallRule -GPOSession $s -DisplayName "APP $AppPort secure only" -Group 'Corp App' `
        -Direction Inbound -Protocol TCP -LocalPort $AppPort -Profile Domain -Action Allow `
        -Authentication Required -Encryption Required -RemoteMachine $remoteMachineSddl | Out-Null

    $qm = New-NetIPsecQuickModeCryptoProposal -Encapsulation ESP -Encryption AES256 -ESPHash SHA256
    $qmSet = New-NetIPsecQuickModeCryptoSet -GPOSession $s -DisplayName 'ESP-AES256-SHA256' -Proposal $qm
    New-NetIPsecRule -GPOSession $s -DisplayName 'Require IPsec APP' -InboundSecurity Require -OutboundSecurity Request `
        -Protocol TCP -LocalPort $AppPort -QuickModeCryptoSet $qmSet.Name | Out-Null
    New-NetIPsecRule -GPOSession $s -DisplayName 'Exempt domain controllers' -RemoteAddress $dcList `
        -InboundSecurity None -OutboundSecurity None | Out-Null
    Save-NetGPO -GPOSession $s
}

# ---- Workstation GPO ----
if ($PSCmdlet.ShouldProcess('SEC-Firewall-Workstations', 'Write logging and IPsec request rule')) {
    $w = Open-NetGPO -PolicyStore "$domain\SEC-Firewall-Workstations"
    Set-NetFirewallProfile -GPOSession $w -Profile Domain -Enabled True -LogBlocked True -LogFileName $logFile `
        -LogMaxSizeKilobytes 8192
    $qmW = New-NetIPsecQuickModeCryptoProposal -Encapsulation ESP -Encryption AES256 -ESPHash SHA256
    $qmSetW = New-NetIPsecQuickModeCryptoSet -GPOSession $w -DisplayName 'ESP-AES256-SHA256' -Proposal $qmW
    New-NetIPsecRule -GPOSession $w -DisplayName 'Request IPsec to APP' -InboundSecurity Request -OutboundSecurity Request `
        -RemoteAddress $AppServerAddress.IPAddressToString -Protocol TCP -RemotePort $AppPort `
        -QuickModeCryptoSet $qmSetW.Name | Out-Null
    New-NetIPsecRule -GPOSession $w -DisplayName 'Exempt domain controllers' -RemoteAddress $dcList `
        -InboundSecurity None -OutboundSecurity None | Out-Null
    Save-NetGPO -GPOSession $w
}

Get-GPO -All | Where-Object DisplayName -like 'SEC-Firewall-*' | Format-Table DisplayName, GpoStatus, ModificationTime -AutoSize
