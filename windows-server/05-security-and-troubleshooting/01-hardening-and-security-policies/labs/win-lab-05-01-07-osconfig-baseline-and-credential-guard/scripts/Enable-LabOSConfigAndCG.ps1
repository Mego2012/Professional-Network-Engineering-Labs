#Requires -RunAsAdministrator
<#
.SYNOPSIS
    win-lab-05-01-07 - enables Credential Guard without UEFI lock and applies/reports the OSConfig member server baseline.
.DESCRIPTION
    -Part CredentialGuard : registry configuration for VBS + Credential Guard (LsaCfgFlags 2 = enabled without lock).
                            A restart is required. Run only on a Gen 2 VM with Secure Boot and vTPM.
    -Part Baseline        : installs Microsoft.OSConfig if missing and applies SecurityBaseline/WS2025/MemberServer.
    -Part Report          : writes a compliance CSV (Name, Status, Reason) to C:\Lab\osconfig-compliance.csv.
    Supports -WhatIf.
#>
[CmdletBinding(SupportsShouldProcess)]
param([Parameter(Mandatory)] [ValidateSet('CredentialGuard', 'Baseline', 'Report')] [string] $Part)
$ErrorActionPreference = 'Stop'
$scenario = 'SecurityBaseline/WS2025/MemberServer'

switch ($Part) {
    'CredentialGuard' {
        if (-not (Confirm-SecureBootUEFI)) { throw 'Secure Boot is off - enable it on the VM first.' }
        if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Enable VBS and Credential Guard (no UEFI lock)')) {
            $dg = 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard'
            New-Item $dg -Force | Out-Null
            Set-ItemProperty $dg -Name EnableVirtualizationBasedSecurity -Value 1 -Type DWord
            Set-ItemProperty $dg -Name RequirePlatformSecurityFeatures -Value 1 -Type DWord   # Secure Boot
            Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa' -Name LsaCfgFlags -Value 2 -Type DWord
            Write-Output 'Restart required.'
        }
    }
    'Baseline' {
        if (-not (Get-Module -ListAvailable Microsoft.OSConfig)) {
            if ($PSCmdlet.ShouldProcess('Microsoft.OSConfig', 'Install module')) { Install-Module Microsoft.OSConfig -Scope AllUsers -Repository PSGallery -Force }
        }
        if ($PSCmdlet.ShouldProcess($scenario, 'Apply default baseline')) {
            Set-OSConfigDesiredConfiguration -Scenario $scenario -Default
            Write-Output 'Baseline applied - restart to complete.'
        }
    }
    'Report' {
        New-Item C:\Lab -ItemType Directory -Force | Out-Null
        $r = Get-OSConfigDesiredConfiguration -Scenario $scenario |
            Select-Object Name, @{ n = 'Status'; e = { $_.Compliance.Status } }, @{ n = 'Reason'; e = { $_.Compliance.Reason } }
        $r | Export-Csv C:\Lab\osconfig-compliance.csv -NoTypeInformation
        $r | Group-Object Status | Select-Object Name, Count
    }
}
