<#
.SYNOPSIS
    Promotes DC01 to the first domain controller of forest corp.example.com.

.DESCRIPTION
    Implements Task 2 of lab win-lab-02-01-first-domain-controller. Run on DC01 after
    Initialize-DomainControllerHost.ps1. The script:
      1. Prompts for the DSRM password as a SecureString (never stored).
      2. Runs Test-ADDSForestInstallation (prerequisite check) and stops on failure.
      3. Runs Install-ADDSForest with integrated DNS, no DNS delegation, and the chosen
         forest/domain functional level. The server reboots automatically unless
         -NoReboot is specified.
    -WhatIf is passed through to Install-ADDSForest, which supports it natively.

.PARAMETER DomainName
    Forest root FQDN (default corp.example.com).

.PARAMETER NetBiosName
    NetBIOS domain name (default CORP).

.PARAMETER FunctionalLevel
    WinThreshold (Windows Server 2016 level, works with 2016-2025 DCs) or Win2025
    (requires every DC to run Windows Server 2025).

.PARAMETER NoReboot
    Do not restart automatically after promotion.

.EXAMPLE
    .\Install-LabForest.ps1 -WhatIf

.EXAMPLE
    .\Install-LabForest.ps1 -FunctionalLevel WinThreshold

.NOTES
    Lab: win-lab-02-01-first-domain-controller. Validation status: static review.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [ValidatePattern('^([a-z0-9-]+\.)+[a-z]{2,}$')]
    [string]$DomainName = 'corp.example.com',

    [ValidatePattern('^[A-Z0-9-]{1,15}$')]
    [string]$NetBiosName = 'CORP',

    [ValidateSet('WinThreshold', 'Win2025')]
    [string]$FunctionalLevel = 'WinThreshold',

    [switch]$NoReboot
)

#Requires -RunAsAdministrator
$ErrorActionPreference = 'Stop'

if (-not (Get-WindowsFeature -Name AD-Domain-Services).Installed) {
    throw 'AD-Domain-Services is not installed. Run Initialize-DomainControllerHost.ps1 first.'
}
if ((Get-CimInstance Win32_ComputerSystem).PartOfDomain) {
    throw "$env:COMPUTERNAME is already a domain member or DC; a new forest needs a workgroup server."
}

Import-Module ADDSDeployment
$dsrm = Read-Host -Prompt 'Directory Services Restore Mode (DSRM) password' -AsSecureString

$params = @{
    DomainName                    = $DomainName
    DomainNetbiosName             = $NetBiosName
    ForestMode                    = $FunctionalLevel
    DomainMode                    = $FunctionalLevel
    InstallDns                    = $true
    CreateDnsDelegation           = $false
    DatabasePath                  = 'C:\Windows\NTDS'
    LogPath                       = 'C:\Windows\NTDS'
    SysvolPath                    = 'C:\Windows\SYSVOL'
    SafeModeAdministratorPassword = $dsrm
}

Write-Verbose 'Running prerequisite checks (Test-ADDSForestInstallation)...'
$test = Test-ADDSForestInstallation @params -WarningAction SilentlyContinue
$test | Select-Object Status, Message | Format-List | Out-String | Write-Verbose
if ($test.Status -ne 'Success') {
    throw "Prerequisite check failed: $($test.Message)"
}

if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, "Install-ADDSForest $DomainName ($NetBiosName), level $FunctionalLevel")) {
    Install-ADDSForest @params -NoRebootOnCompletion:$NoReboot -Force
}
