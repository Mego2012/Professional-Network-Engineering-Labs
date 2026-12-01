<#
.SYNOPSIS
    Builds and registers the HelpDesk JEA endpoint on a member server.

.DESCRIPTION
    Implements Task 3 of lab win-lab-01-02-powershell-remoting-jea. Run on SRV01 as a
    local administrator. The script:
      1. Creates module LabJEA under C:\Program Files\WindowsPowerShell\Modules with a
         RoleCapabilities folder (required location for .psrc files).
      2. Creates role capability HelpDeskOperator.psrc that exposes:
           - Get-Service, Get-Process, Get-WinEvent (System log only)
           - Restart-Service limited to Spooler and W32Time
           - Get-NetIPConfiguration, Test-NetConnection, Resolve-DnsName
           - Clear-DnsClientCache, ipconfig.exe (external)
      3. Creates HelpDesk.pssc (RestrictedRemoteServer, virtual account, transcripts,
         role mapping for CORP\GG-SRV-Helpdesk).
      4. Validates and registers the endpoint (restarts WinRM: existing sessions drop).

.PARAMETER EndpointName
    Name of the session configuration (default HelpDesk).

.PARAMETER HelpDeskGroup
    Domain group mapped to the HelpDeskOperator role.

.PARAMETER TranscriptDirectory
    Folder for JEA session transcripts.

.EXAMPLE
    .\Install-HelpDeskJeaEndpoint.ps1 -WhatIf

.EXAMPLE
    .\Install-HelpDeskJeaEndpoint.ps1 -HelpDeskGroup 'CORP\GG-SRV-Helpdesk' -Confirm:$false

.NOTES
    Lab: win-lab-01-02-powershell-remoting-jea. Validation status: static review.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [ValidatePattern('^[A-Za-z][A-Za-z0-9.-]{1,40}$')]
    [string]$EndpointName = 'HelpDesk',

    [ValidatePattern('^[A-Za-z0-9-]+\\[A-Za-z0-9 _.-]+$')]
    [string]$HelpDeskGroup = 'CORP\GG-SRV-Helpdesk',

    [ValidateNotNullOrEmpty()]
    [string]$TranscriptDirectory = 'C:\ProgramData\JEA\Transcripts'
)

$ErrorActionPreference = 'Stop'

$moduleRoot = Join-Path $env:ProgramFiles 'WindowsPowerShell\Modules\LabJEA'
$rcDir = Join-Path $moduleRoot 'RoleCapabilities'
$psrcPath = Join-Path $rcDir 'HelpDeskOperator.psrc'
$psscPath = Join-Path $env:ProgramData "JEA\$EndpointName.pssc"

# 1. Module skeleton - a manifest makes the folder a discoverable module
foreach ($dir in $rcDir, $TranscriptDirectory, (Split-Path $psscPath)) {
    if (-not (Test-Path $dir) -and $PSCmdlet.ShouldProcess($dir, 'Create directory')) {
        New-Item -Path $dir -ItemType Directory -Force | Out-Null
    }
}
$manifest = Join-Path $moduleRoot 'LabJEA.psd1'
if (-not (Test-Path $manifest) -and $PSCmdlet.ShouldProcess($manifest, 'Create module manifest')) {
    New-ModuleManifest -Path $manifest -ModuleVersion '1.0.0' -Description 'Lab JEA role capabilities'
}

# 2. Role capability
$roleParams = @{
    Path                    = $psrcPath
    Description             = 'HelpDesk operator: read status, restart print spooler and time service'
    VisibleCmdlets          = @(
        'Get-Service', 'Get-Process', 'Get-NetIPConfiguration', 'Resolve-DnsName', 'Clear-DnsClientCache',
        @{ Name = 'Restart-Service'; Parameters = @{ Name = 'Name'; ValidateSet = 'Spooler', 'W32Time' } },
        @{ Name = 'Get-WinEvent'; Parameters = @(
                @{ Name = 'LogName'; ValidateSet = 'System' },
                @{ Name = 'MaxEvents'; ValidatePattern = '^\d{1,3}$' }) },
        @{ Name = 'Test-NetConnection'; Parameters = @(
                @{ Name = 'ComputerName'; ValidatePattern = '^[A-Za-z0-9.-]+$' },
                @{ Name = 'Port'; ValidatePattern = '^\d{1,5}$' }) }
    )
    VisibleExternalCommands = 'C:\Windows\System32\ipconfig.exe'
}
if ($PSCmdlet.ShouldProcess($psrcPath, 'Create role capability file')) {
    New-PSRoleCapabilityFile @roleParams
}

# 3. Session configuration
$sessionParams = @{
    Path                = $psscPath
    SessionType         = 'RestrictedRemoteServer'
    RunAsVirtualAccount = $true
    TranscriptDirectory = $TranscriptDirectory
    LanguageMode        = 'NoLanguage'
    RoleDefinitions     = @{ $HelpDeskGroup = @{ RoleCapabilities = 'HelpDeskOperator' } }
    Description         = 'JEA endpoint for HelpDesk operators'
}
if ($PSCmdlet.ShouldProcess($psscPath, 'Create session configuration file')) {
    New-PSSessionConfigurationFile @sessionParams
    if (-not (Test-PSSessionConfigurationFile -Path $psscPath)) {
        throw "Session configuration file $psscPath failed validation."
    }
}

# 4. Register (restarts WinRM)
if ($PSCmdlet.ShouldProcess($EndpointName, 'Register-PSSessionConfiguration (restarts WinRM)')) {
    if (Get-PSSessionConfiguration -Name $EndpointName -ErrorAction SilentlyContinue) {
        Unregister-PSSessionConfiguration -Name $EndpointName -Force
    }
    Register-PSSessionConfiguration -Name $EndpointName -Path $psscPath -Force | Out-Null
}

Get-PSSessionConfiguration -Name $EndpointName -ErrorAction SilentlyContinue |
    Select-Object Name, RunAsVirtualAccount, SessionType, Permission
