#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Builds SRV-NPS02 as a copy of SRV-NPS01 for lab 03-03-03.

.DESCRIPTION
    Installs the NPAS role, registers the server in AD (RAS and IAS Servers group), imports the
    configuration exported from SRV-NPS01 with Export-NpsConfiguration, enables NPS auditing and the
    NPS firewall rules. The export contains RADIUS shared secrets: keep it on an admin-only path and
    delete it after the import (-RemoveImportFile).

.PARAMETER ImportPath
    XML file exported from SRV-NPS01.

.PARAMETER Domain
    AD domain (default corp.example.com).

.PARAMETER RemoveImportFile
    Delete the export file after a successful import.

.EXAMPLE
    .\Copy-NpsLabConfiguration.ps1 -ImportPath C:\NPS\nps01.xml -WhatIf

.NOTES
    Lab: win-lab-03-03-03-radius-8021x-fault-hunt. Static review only - not executed on an emulator.
    After the import, re-select SRV-NPS02's own certificate in every PEAP policy (NPS console).
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateScript({ Test-Path -Path $_ -PathType Leaf })]
    [string]$ImportPath,

    [ValidatePattern('^[a-z0-9.-]+$')]
    [string]$Domain = 'corp.example.com',

    [switch]$RemoveImportFile
)

$ErrorActionPreference = 'Stop'

if (-not (Get-WindowsFeature -Name NPAS).Installed) {
    if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Install NPAS')) {
        Install-WindowsFeature -Name NPAS -IncludeManagementTools | Out-Null
    }
}

if ($PSCmdlet.ShouldProcess($Domain, "Register $env:COMPUTERNAME in RAS and IAS Servers")) {
    & netsh.exe ras add registeredserver domain=$Domain server=$env:COMPUTERNAME
}

Import-Module NPS
if ($PSCmdlet.ShouldProcess($ImportPath, 'Import NPS configuration (clients, policies, settings)')) {
    Import-NpsConfiguration -Path $ImportPath
    if ($RemoveImportFile) { Remove-Item -Path $ImportPath -Force }
}

if ($PSCmdlet.ShouldProcess('Network Policy Server', 'Enable auditing and firewall rules')) {
    & auditpol.exe /set /subcategory:"Network Policy Server" /success:enable /failure:enable | Out-Null
    Get-NetFirewallRule -DisplayGroup 'Network Policy Server' | Enable-NetFirewallRule
}

$serverAuth = '1.3.6.1.5.5.7.3.1'
$cert = Get-ChildItem -Path Cert:\LocalMachine\My | Where-Object {
    $_.HasPrivateKey -and $_.NotAfter -gt (Get-Date) -and ($_.EnhancedKeyUsageList.ObjectId -contains $serverAuth)
}
if (-not $cert) { Write-Warning 'No Server Authentication certificate on this server - enrol RAS and IAS Server before testing PEAP.' }

Get-NpsRadiusClient | Format-Table Name, Address, Enabled -AutoSize
Write-Warning 'Now re-select this server''s own certificate in the PEAP settings of every network policy.'
