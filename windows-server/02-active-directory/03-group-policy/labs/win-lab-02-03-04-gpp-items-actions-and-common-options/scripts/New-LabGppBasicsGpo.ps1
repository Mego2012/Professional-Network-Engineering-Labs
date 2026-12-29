<#
.SYNOPSIS
    Creates GPO U-GPP-Basics, links it to OU=Users,OU=Corp and adds the registry preference items that can be
    created from PowerShell (one per action: Create, Replace, Update, Delete).

.DESCRIPTION
    Task 2 of lab win-lab-02-03-04-gpp-items-actions-and-common-options. Run on DC01 (GPMC/GroupPolicy module).
    Only registry preferences have cmdlets (Set-GPPrefRegistryValue); the other item types of the lab are created
    in the Group Policy Management Editor (Task 3). Items written:
      HKCU\Software\Corp\GppLab  CreateValue  = 'created'   action Create  (only if missing)
      HKCU\Software\Corp\GppLab  ReplaceValue = 'replaced'  action Replace (delete + recreate on every refresh)
      HKCU\Software\Corp\GppLab  UpdateValue  = 'updated'   action Update  (create or modify, keep other data)
      HKCU\Software\Corp\GppLab  OldValue                   action Delete  (removed on every refresh)

.PARAMETER GpoName
    Default U-GPP-Basics.

.PARAMETER TargetOu
    Link target. Default OU=Users,OU=Corp,DC=corp,DC=example,DC=com.

.EXAMPLE
    .\New-LabGppBasicsGpo.ps1 -WhatIf

.NOTES
    Lab: win-lab-02-03-04-gpp-items-actions-and-common-options. Validation status: static review - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateNotNullOrEmpty()]
    [string]$GpoName = 'U-GPP-Basics',

    [ValidateNotNullOrEmpty()]
    [string]$TargetOu = 'OU=Users,OU=Corp,DC=corp,DC=example,DC=com'
)

$ErrorActionPreference = 'Stop'
Import-Module GroupPolicy

if ($PSCmdlet.ShouldProcess($GpoName, "Create GPO and link to $TargetOu")) {
    $gpo = Get-GPO -Name $GpoName -ErrorAction SilentlyContinue
    if (-not $gpo) { $gpo = New-GPO -Name $GpoName -Comment 'Lab 02-03-04: preference item types and actions' }
    if ((Get-GPInheritance -Target $TargetOu).GpoLinks.DisplayName -notcontains $GpoName) {
        $null = New-GPLink -Name $GpoName -Target $TargetOu -LinkEnabled Yes
    }
    # User-side GPO: the computer half is unused, so disable it (faster processing, clearer intent).
    $gpo.GpoStatus = 'ComputerSettingsDisabled'
}

$key = 'HKCU\Software\Corp\GppLab'
$items = @(
    @{ ValueName = 'CreateValue'; Value = 'created'; Action = 'Create'; Order = 1 }
    @{ ValueName = 'ReplaceValue'; Value = 'replaced'; Action = 'Replace'; Order = 2 }
    @{ ValueName = 'UpdateValue'; Value = 'updated'; Action = 'Update'; Order = 3 }
)
foreach ($i in $items) {
    if ($PSCmdlet.ShouldProcess("$key\$($i.ValueName)", "Registry preference, action $($i.Action)")) {
        $null = Set-GPPrefRegistryValue -Name $GpoName -Context User -Key $key -ValueName $i.ValueName `
            -Value $i.Value -Type String -Action $i.Action -Order $i.Order
    }
}
if ($PSCmdlet.ShouldProcess("$key\OldValue", 'Registry preference, action Delete')) {
    $null = Set-GPPrefRegistryValue -Name $GpoName -Context User -Key $key -ValueName 'OldValue' -Action Delete -Order 4
}

Get-GPPrefRegistryValue -Name $GpoName -Context User -Key $key -ErrorAction SilentlyContinue |
    Select-Object ValueName, Value, Action, Order
