#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Builds the healthy baseline of lab 03-04-03 (run per role: DC, FileServer, WebServer).

.DESCRIPTION
    DC         : creates OU=Servers, moves SRV-FS01/SRV-WEB01 into it, creates and links GPO FW-Hunt-Baseline
                 (all profiles on, inbound Block, outbound Allow, dropped-packet logging, ICMP echo allowed).
    FileServer : creates C:\Shares\AppData, shares it as AppData, adds local rule 'HUNT FILE SMB-In' (TCP 445,
                 LocalSubnet, Domain profile) and enables 'Filtering Platform Packet Drop' failure auditing.
    WebServer  : installs IIS, creates site Intranet on TCP 8080, adds local rule 'HUNT WEB App 8080-In'
                 (10.0.100.0/24, Domain profile) and the same audit setting.
    Every change honours -WhatIf.

.PARAMETER Role
    DC, FileServer or WebServer.

.EXAMPLE
    .\Initialize-FirewallHuntBaseline.ps1 -Role DC -WhatIf

.NOTES
    Lab: win-lab-03-04-03-firewall-outage-hunt. Static review only - not executed on an emulator.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateSet('DC', 'FileServer', 'WebServer')]
    [string]$Role
)

$ErrorActionPreference = 'Stop'

function Enable-LabWfpAudit {
    [CmdletBinding(SupportsShouldProcess)]
    param()
    if ($PSCmdlet.ShouldProcess('Filtering Platform Packet Drop / Connection', 'Enable failure auditing (auditpol)')) {
        & auditpol.exe /set /subcategory:"Filtering Platform Packet Drop" /failure:enable | Out-Null
        & auditpol.exe /set /subcategory:"Filtering Platform Connection" /failure:enable | Out-Null
    }
}

switch ($Role) {
    'DC' {
        Import-Module ActiveDirectory, GroupPolicy
        $domain = (Get-ADDomain).DNSRoot
        $base = (Get-ADDomain).DistinguishedName
        $ou = "OU=Servers,$base"
        if (-not (Get-ADOrganizationalUnit -Filter "DistinguishedName -eq '$ou'") -and $PSCmdlet.ShouldProcess($ou, 'Create OU')) {
            New-ADOrganizationalUnit -Name 'Servers' -Path $base
        }
        foreach ($name in 'SRV-FS01', 'SRV-WEB01') {
            $c = Get-ADComputer -Identity $name
            if ($c.DistinguishedName -notlike "*,$ou" -and $PSCmdlet.ShouldProcess($name, "Move to $ou")) {
                Move-ADObject -Identity $c.DistinguishedName -TargetPath $ou
            }
        }
        $gpo = 'FW-Hunt-Baseline'
        if (-not (Get-GPO -Name $gpo -ErrorAction SilentlyContinue) -and $PSCmdlet.ShouldProcess($gpo, 'Create and link GPO')) {
            New-GPO -Name $gpo -Comment 'Lab 03-04-03 healthy firewall baseline' | New-GPLink -Target $ou -LinkEnabled Yes | Out-Null
        }
        if ($PSCmdlet.ShouldProcess($gpo, 'Write profile settings and ICMP rule')) {
            $s = Open-NetGPO -PolicyStore "$domain\$gpo"
            Set-NetFirewallProfile -GPOSession $s -Profile Domain, Private, Public -Enabled True -DefaultInboundAction Block `
                -DefaultOutboundAction Allow -LogBlocked True -LogMaxSizeKilobytes 16384 `
                -LogFileName '%systemroot%\system32\LogFiles\Firewall\pfirewall.log'
            New-NetFirewallRule -GPOSession $s -DisplayName 'HUNT ICMPv4 Echo-In' -Direction Inbound -Action Allow `
                -Protocol ICMPv4 -IcmpType 8 -RemoteAddress LocalSubnet | Out-Null
            Save-NetGPO -GPOSession $s
        }
    }
    'FileServer' {
        $path = 'C:\Shares\AppData'
        if (-not (Test-Path $path) -and $PSCmdlet.ShouldProcess($path, 'Create folder')) { New-Item -Path $path -ItemType Directory | Out-Null }
        if (-not (Get-SmbShare -Name 'AppData' -ErrorAction SilentlyContinue) -and $PSCmdlet.ShouldProcess('AppData', 'Create SMB share')) {
            New-SmbShare -Name 'AppData' -Path $path -ChangeAccess "$env:USERDOMAIN\Domain Users" -FullAccess "$env:USERDOMAIN\Domain Admins" | Out-Null
            Set-Content -Path (Join-Path $path 'catalog.txt') -Value 'Corp Example intranet catalog - lab data'
        }
        if (-not (Get-NetFirewallRule -DisplayName 'HUNT FILE SMB-In' -ErrorAction SilentlyContinue) -and
            $PSCmdlet.ShouldProcess('HUNT FILE SMB-In', 'Create local firewall rule')) {
            New-NetFirewallRule -DisplayName 'HUNT FILE SMB-In' -Direction Inbound -Action Allow -Protocol TCP -LocalPort 445 `
                -RemoteAddress LocalSubnet -Profile Domain | Out-Null
        }
        Enable-LabWfpAudit
    }
    'WebServer' {
        if ($PSCmdlet.ShouldProcess('Web-Server', 'Install IIS')) { Install-WindowsFeature -Name Web-Server -IncludeManagementTools | Out-Null }
        $site = 'C:\inetpub\intranet'
        if ($PSCmdlet.ShouldProcess('Intranet', 'Create IIS site on TCP 8080')) {
            Import-Module WebAdministration
            New-Item -Path $site -ItemType Directory -Force | Out-Null
            Set-Content -Path (Join-Path $site 'index.html') -Value '<h1>Corp Example intranet - SRV-WEB01</h1>'
            if (-not (Get-Website -Name 'Intranet')) { New-Website -Name 'Intranet' -Port 8080 -PhysicalPath $site | Out-Null }
        }
        if (-not (Get-NetFirewallRule -DisplayName 'HUNT WEB App 8080-In' -ErrorAction SilentlyContinue) -and
            $PSCmdlet.ShouldProcess('HUNT WEB App 8080-In', 'Create local firewall rule')) {
            New-NetFirewallRule -DisplayName 'HUNT WEB App 8080-In' -Direction Inbound -Action Allow -Protocol TCP -LocalPort 8080 `
                -RemoteAddress 10.0.100.0/24 -Profile Domain | Out-Null
        }
        Enable-LabWfpAudit
    }
}
Write-Output "Baseline for role $Role done. Run gpupdate /force on SRV-FS01 and SRV-WEB01, then checkpoint all VMs as 'baseline'."
