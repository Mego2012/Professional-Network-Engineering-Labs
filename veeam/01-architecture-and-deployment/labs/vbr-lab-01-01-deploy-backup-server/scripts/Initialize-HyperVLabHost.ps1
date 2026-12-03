<#
.SYNOPSIS
    Prepares HV01 as the Hyper-V host protected by Veeam in the lab.

.DESCRIPTION
    Implements Task 3 of lab vbr-lab-01-01-deploy-backup-server. Run on HV01 (a domain
    member of corp.example.com). The script:
      1. Installs the Hyper-V role and management tools if missing (reboot required).
      2. Creates an internal virtual switch 'NESTED-SW' for the nested test VMs.
      3. Adds the domain account CORP\svc-vbr-hv to the local Administrators group, which is
         the right Veeam needs on a Hyper-V host (it does NOT need Domain Admins).
      4. Enables the inbound File and Printer Sharing (SMB-In) rule so the backup server can
         push Veeam components over TCP 445. Veeam setup creates its own rules for
         6160/6162/6163 and the 2500-3300 data mover range when it installs components.

    On the PHYSICAL lab host (not in this script) enable nested virtualization for the HV01 VM:
        Set-VMProcessor -VMName HV01 -ExposeVirtualizationExtensions $true

.PARAMETER ServiceAccount
    Account granted local Administrators (default CORP\svc-vbr-hv).

.PARAMETER SwitchName
    Name of the internal switch for nested VMs (default NESTED-SW).

.EXAMPLE
    .\Initialize-HyperVLabHost.ps1 -WhatIf

.NOTES
    Lab: vbr-lab-01-01-deploy-backup-server. Validation status: static review.
    Veeam PowerShell reference: https://helpcenter.veeam.com/docs/vbr/powershell/
    Required permissions for Hyper-V hosts: see "Permissions" in the VBR Hyper-V User Guide.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidatePattern('^[A-Za-z0-9-]+\\[A-Za-z0-9._-]+$')]
    [string]$ServiceAccount = 'CORP\svc-vbr-hv',

    [ValidatePattern('^[A-Za-z0-9-]+$')]
    [string]$SwitchName = 'NESTED-SW'
)

#Requires -RunAsAdministrator
$ErrorActionPreference = 'Stop'

$feature = Get-WindowsFeature -Name Hyper-V
if (-not $feature.Installed) {
    if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Install Hyper-V role and management tools')) {
        Install-WindowsFeature -Name Hyper-V -IncludeManagementTools | Out-Null
        Write-Warning 'Hyper-V installed: restart HV01, then run this script again.'
        return
    }
}

if (-not (Get-VMSwitch -Name $SwitchName -ErrorAction SilentlyContinue)) {
    if ($PSCmdlet.ShouldProcess($SwitchName, 'Create internal Hyper-V switch')) {
        New-VMSwitch -Name $SwitchName -SwitchType Internal | Out-Null
    }
}

$members = Get-LocalGroupMember -Group 'Administrators' | Select-Object -ExpandProperty Name
if ($members -notcontains $ServiceAccount) {
    if ($PSCmdlet.ShouldProcess('Administrators', "Add $ServiceAccount")) {
        Add-LocalGroupMember -Group 'Administrators' -Member $ServiceAccount
    }
}

if ($PSCmdlet.ShouldProcess('File and Printer Sharing (SMB-In)', 'Enable firewall rule')) {
    Enable-NetFirewallRule -Name 'FPS-SMB-In-TCP'
}

[pscustomobject]@{
    Host           = $env:COMPUTERNAME
    HyperV         = (Get-WindowsFeature -Name Hyper-V).Installed
    NestedSwitch   = $SwitchName
    ServiceAccount = $ServiceAccount
    TestVMs        = (Get-VM -ErrorAction SilentlyContinue | Measure-Object).Count
}
