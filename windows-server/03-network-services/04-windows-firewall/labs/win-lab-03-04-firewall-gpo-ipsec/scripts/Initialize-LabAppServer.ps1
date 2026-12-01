#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Installs IIS on SRV-APP01 and binds a test site to the application port.

.DESCRIPTION
    Simulates the finance application for lab win-lab-03-04-firewall-gpo-ipsec:
    installs Web-Server with the management tools, writes a small test page and
    adds an HTTP binding on the chosen port to the Default Web Site. No firewall
    rule is created locally on purpose - access is granted by Group Policy only.

.PARAMETER Port
    TCP port for the test binding. Default 8443.

.EXAMPLE
    .\Initialize-LabAppServer.ps1 -Port 8443 -WhatIf

.NOTES
    Lab: win-lab-03-04-firewall-gpo-ipsec. HTTP is used to avoid a certificate dependency;
    confidentiality on the wire is provided by IPsec ESP in this lab.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateRange(1024, 65535)]
    [int]$Port = 8443
)

$ErrorActionPreference = 'Stop'

if (-not (Get-WindowsFeature -Name Web-Server).Installed) {
    if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Install IIS (Web-Server)')) {
        Install-WindowsFeature -Name Web-Server -IncludeManagementTools | Out-Null
    }
}
Import-Module WebAdministration

$page = Join-Path -Path $env:SystemDrive -ChildPath 'inetpub\wwwroot\index.html'
if ($PSCmdlet.ShouldProcess($page, 'Write test page')) {
    Set-Content -Path $page -Value "<html><body><h1>Finance App on $env:COMPUTERNAME</h1></body></html>" -Encoding UTF8
}

if (-not (Get-WebBinding -Name 'Default Web Site' -Protocol http -Port $Port)) {
    if ($PSCmdlet.ShouldProcess('Default Web Site', "Add HTTP binding on port $Port")) {
        New-WebBinding -Name 'Default Web Site' -Protocol http -Port $Port -IPAddress '*'
    }
}

Get-WebBinding -Name 'Default Web Site' | Format-Table protocol, bindingInformation -AutoSize
