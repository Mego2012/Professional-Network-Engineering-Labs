<#
.SYNOPSIS
    Creates, configures, links and filters the lab GPOs.

.DESCRIPTION
    Implements Tasks 2-5 of lab win-lab-02-03-gpo-design-and-filtering. Run on DC01 as a
    Domain Admin (GroupPolicy and ActiveDirectory modules).

    GPOs created (idempotent):
      CORP-C-Baseline           -> OU=Corp (ENFORCED)
          Computer: logon banner (LegalNoticeCaption/Text), PowerShell script block logging
          User half disabled.
      CORP-U-Finance-Desktop    -> OU=Users,OU=Corp
          User: password-protected screen saver after 600 s; registry preference
          HKCU\Software\Corp\Department = Finance. Computer half disabled.
          Security filtering: Authenticated Users = Read, GG-Finance-Users = Apply.
      CORP-C-Win11-Workstations -> OU=Workstations,OU=Computers,OU=Corp
          Computer: SmartScreen enabled. WMI filter linked by New-LabWmiFilter.ps1.
      CORP-C-Kiosk-Loopback     -> OU=Kiosks,OU=Computers,OU=Corp (OU created if missing)
          Computer: loopback MERGE. User: remove Control Panel/Settings access.
      OU=Admin gets Block Inheritance (only ENFORCED domain-level links would still reach it).

.PARAMETER DomainDN
    Domain distinguished name.

.PARAMETER FilterGroup
    Group that receives Apply on CORP-U-Finance-Desktop.

.PARAMETER LoopbackMode
    Merge (1) or Replace (2).

.EXAMPLE
    .\New-LabGpoSet.ps1 -WhatIf

.EXAMPLE
    .\New-LabGpoSet.ps1 -LoopbackMode Replace

.NOTES
    Lab: win-lab-02-03-gpo-design-and-filtering. Validation status: static review.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidatePattern('^DC=[^,]+(,DC=[^,]+)+$')]
    [string]$DomainDN = 'DC=corp,DC=example,DC=com',

    [ValidateNotNullOrEmpty()]
    [string]$FilterGroup = 'GG-Finance-Users',

    [ValidateSet('Merge', 'Replace')]
    [string]$LoopbackMode = 'Merge'
)

#Requires -Modules GroupPolicy, ActiveDirectory
$ErrorActionPreference = 'Stop'

$corp = "OU=Corp,$DomainDN"
$usersOU = "OU=Users,$corp"
$wksOU = "OU=Workstations,OU=Computers,$corp"
$kioskOU = "OU=Kiosks,OU=Computers,$corp"
$adminOU = "OU=Admin,$DomainDN"

if (-not (Get-ADOrganizationalUnit -Filter "DistinguishedName -eq '$kioskOU'") -and
    $PSCmdlet.ShouldProcess($kioskOU, 'Create OU')) {
    New-ADOrganizationalUnit -Name Kiosks -Path "OU=Computers,$corp" -ProtectedFromAccidentalDeletion $true
}

function Get-OrCreateLabGpo {
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$Name, [string]$Comment)
    $gpo = Get-GPO -Name $Name -ErrorAction SilentlyContinue
    if (-not $gpo -and $PSCmdlet.ShouldProcess($Name, 'New-GPO')) {
        $gpo = New-GPO -Name $Name -Comment $Comment
    }
    $gpo
}

function Set-LabGpoLink {
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$Name, [string]$Target, [switch]$Enforced)
    $linked = (Get-GPInheritance -Target $Target).GpoLinks | Where-Object DisplayName -eq $Name
    if (-not $linked -and $PSCmdlet.ShouldProcess($Target, "Link $Name")) {
        New-GPLink -Name $Name -Target $Target -LinkEnabled Yes | Out-Null
    }
    if ($Enforced -and $PSCmdlet.ShouldProcess($Target, "Enforce link $Name")) {
        Set-GPLink -Name $Name -Target $Target -Enforced Yes | Out-Null
    }
}

# --- CORP-C-Baseline ---
$baseline = Get-OrCreateLabGpo -Name 'CORP-C-Baseline' -Comment 'Computer baseline for all Corp objects (enforced)'
if ($baseline -and $PSCmdlet.ShouldProcess('CORP-C-Baseline', 'Configure settings')) {
    $sys = 'HKLM\Software\Microsoft\Windows\CurrentVersion\Policies\System'
    Set-GPRegistryValue -Name 'CORP-C-Baseline' -Key $sys -ValueName LegalNoticeCaption -Type String -Value 'Corp authorised use only' | Out-Null
    Set-GPRegistryValue -Name 'CORP-C-Baseline' -Key $sys -ValueName LegalNoticeText -Type String `
        -Value 'This system is for authorised Corp users. Activity is logged.' | Out-Null
    Set-GPRegistryValue -Name 'CORP-C-Baseline' -Key 'HKLM\Software\Policies\Microsoft\Windows\PowerShell\ScriptBlockLogging' `
        -ValueName EnableScriptBlockLogging -Type DWord -Value 1 | Out-Null
    $baseline.GpoStatus = 'UserSettingsDisabled'
}
Set-LabGpoLink -Name 'CORP-C-Baseline' -Target $corp -Enforced

# --- CORP-U-Finance-Desktop ---
$fin = Get-OrCreateLabGpo -Name 'CORP-U-Finance-Desktop' -Comment 'Finance user desktop settings'
if ($fin -and $PSCmdlet.ShouldProcess('CORP-U-Finance-Desktop', 'Configure settings and security filtering')) {
    $desk = 'HKCU\Software\Policies\Microsoft\Windows\Control Panel\Desktop'
    Set-GPRegistryValue -Name 'CORP-U-Finance-Desktop' -Key $desk -ValueName ScreenSaveActive -Type String -Value '1' | Out-Null
    Set-GPRegistryValue -Name 'CORP-U-Finance-Desktop' -Key $desk -ValueName ScreenSaverIsSecure -Type String -Value '1' | Out-Null
    Set-GPRegistryValue -Name 'CORP-U-Finance-Desktop' -Key $desk -ValueName ScreenSaveTimeOut -Type String -Value '600' | Out-Null
    Set-GPPrefRegistryValue -Name 'CORP-U-Finance-Desktop' -Context User -Action Update -Key 'HKCU\Software\Corp' `
        -ValueName Department -Type String -Value 'Finance' | Out-Null
    $fin.GpoStatus = 'ComputerSettingsDisabled'
    # MS16-072-safe filtering: keep Read for Authenticated Users, Apply only for the group
    Set-GPPermission -Name 'CORP-U-Finance-Desktop' -TargetName 'Authenticated Users' -TargetType Group -PermissionLevel GpoRead -Replace | Out-Null
    Set-GPPermission -Name 'CORP-U-Finance-Desktop' -TargetName $FilterGroup -TargetType Group -PermissionLevel GpoApply | Out-Null
}
Set-LabGpoLink -Name 'CORP-U-Finance-Desktop' -Target $usersOU

# --- CORP-C-Win11-Workstations ---
$w11 = Get-OrCreateLabGpo -Name 'CORP-C-Win11-Workstations' -Comment 'Windows 11 workstation settings (WMI filtered)'
if ($w11 -and $PSCmdlet.ShouldProcess('CORP-C-Win11-Workstations', 'Configure settings')) {
    Set-GPRegistryValue -Name 'CORP-C-Win11-Workstations' -Key 'HKLM\Software\Policies\Microsoft\Windows\System' `
        -ValueName EnableSmartScreen -Type DWord -Value 1 | Out-Null
    $w11.GpoStatus = 'UserSettingsDisabled'
}
Set-LabGpoLink -Name 'CORP-C-Win11-Workstations' -Target $wksOU

# --- CORP-C-Kiosk-Loopback ---
$kiosk = Get-OrCreateLabGpo -Name 'CORP-C-Kiosk-Loopback' -Comment 'Loopback for shared kiosk PCs'
if ($kiosk -and $PSCmdlet.ShouldProcess('CORP-C-Kiosk-Loopback', "Configure loopback $LoopbackMode")) {
    $mode = if ($LoopbackMode -eq 'Merge') { 1 } else { 2 }
    Set-GPRegistryValue -Name 'CORP-C-Kiosk-Loopback' -Key 'HKLM\Software\Policies\Microsoft\Windows\System' `
        -ValueName UserPolicyMode -Type DWord -Value $mode | Out-Null
    Set-GPRegistryValue -Name 'CORP-C-Kiosk-Loopback' -Key 'HKCU\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer' `
        -ValueName NoControlPanel -Type DWord -Value 1 | Out-Null
}
Set-LabGpoLink -Name 'CORP-C-Kiosk-Loopback' -Target $kioskOU

# --- Block inheritance on OU=Admin ---
if (-not (Get-GPInheritance -Target $adminOU).GpoInheritanceBlocked -and
    $PSCmdlet.ShouldProcess($adminOU, 'Block inheritance')) {
    Set-GPInheritance -Target $adminOU -IsBlocked Yes | Out-Null
}

foreach ($t in $corp, $usersOU, $wksOU, $kioskOU, $adminOU) {
    $inh = Get-GPInheritance -Target $t -ErrorAction SilentlyContinue
    [pscustomobject]@{
        Target    = $t
        Blocked   = $inh.GpoInheritanceBlocked
        Direct    = ($inh.GpoLinks.DisplayName -join ', ')
        Effective = ($inh.InheritedGpoLinks.DisplayName -join ' > ')
    }
}
