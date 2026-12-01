<#
.SYNOPSIS
    Installs a defined set of roles/features on a local or remote server.

.DESCRIPTION
    Implements Task 4 of lab win-lab-01-01-server-core-deployment. Uses the ServerManager
    module (Install-WindowsFeature). For features whose payload is not in the local
    component store (for example NET-Framework-Core), pass -Source pointing at the
    \sources\sxs folder of matching installation media.

    The default feature set prepares SRV01 to become a file server and future DNS server:
      FS-FileServer, DNS, Windows-Server-Backup, NET-Framework-Core
    Management tools are added with -IncludeManagementTools (on Server Core only the
    PowerShell modules are installed; consoles run on MGMT01).

.PARAMETER ComputerName
    Target server. Defaults to the local computer. Remote install uses WinRM.

.PARAMETER FeatureName
    Feature names as returned by Get-WindowsFeature.

.PARAMETER Source
    Alternate payload source, e.g. D:\sources\sxs or wim:D:\sources\install.wim:2.

.PARAMETER Credential
    Optional credential for the remote server (required in a workgroup lab).

.EXAMPLE
    .\Install-LabFeatureSet.ps1 -ComputerName SRV01 -Credential (Get-Credential SRV01\Administrator) -WhatIf

.EXAMPLE
    .\Install-LabFeatureSet.ps1 -FeatureName NET-Framework-Core -Source D:\sources\sxs

.NOTES
    Lab: win-lab-01-01-server-core-deployment. Validation status: static review.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateNotNullOrEmpty()]
    [string]$ComputerName = $env:COMPUTERNAME,

    [ValidateNotNullOrEmpty()]
    [string[]]$FeatureName = @('FS-FileServer', 'DNS', 'Windows-Server-Backup', 'NET-Framework-Core'),

    [ValidateNotNullOrEmpty()]
    [string]$Source,

    [System.Management.Automation.PSCredential]
    [System.Management.Automation.Credential()]
    $Credential = [System.Management.Automation.PSCredential]::Empty
)

$ErrorActionPreference = 'Stop'

$common = @{ ComputerName = $ComputerName }
if ($Credential -ne [System.Management.Automation.PSCredential]::Empty) { $common.Credential = $Credential }

$state = Get-WindowsFeature -Name $FeatureName @common
$missing = $state | Where-Object { -not $_.Installed }
$removed = $missing | Where-Object { $_.InstallState -eq 'Removed' }

if ($removed -and -not $Source) {
    Write-Warning ("Payload removed for: {0}. Supply -Source (e.g. D:\sources\sxs) or the install will fail with 0x800f0906/0x800f081f." -f ($removed.Name -join ', '))
}

if (-not $missing) {
    Write-Output "All requested features are already installed on $ComputerName."
}
elseif ($PSCmdlet.ShouldProcess($ComputerName, "Install-WindowsFeature $($missing.Name -join ', ')")) {
    $params = @{ Name = $missing.Name; IncludeManagementTools = $true } + $common
    if ($Source) { $params.Source = $Source }
    $result = Install-WindowsFeature @params
    $result | Select-Object Success, RestartNeeded, ExitCode,
        @{ Name = 'Features'; Expression = { $_.FeatureResult.Name -join ', ' } }
    if ($result.RestartNeeded -eq 'Yes') {
        Write-Warning "$ComputerName needs a restart to finish the installation."
    }
}

Get-WindowsFeature -Name $FeatureName @common | Select-Object Name, DisplayName, InstallState
