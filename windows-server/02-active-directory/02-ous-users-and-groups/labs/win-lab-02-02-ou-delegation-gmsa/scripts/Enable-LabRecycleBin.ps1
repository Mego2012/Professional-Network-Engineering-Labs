<#
.SYNOPSIS
    Enables the AD Recycle Bin and demonstrates deleting and restoring a user.

.DESCRIPTION
    Implements Task 6 of lab win-lab-02-02-ou-delegation-gmsa. Run on DC01 as an
    Enterprise Admin.
      * Enables 'Recycle Bin Feature' for the forest if not already enabled
        (IRREVERSIBLE - this is why it needs ConfirmImpact High).
      * With -RestoreSamAccountName, finds the deleted user in the Deleted Objects
        container and restores it with Restore-ADObject (group memberships included).

.PARAMETER ForestName
    Forest root domain.

.PARAMETER RestoreSamAccountName
    sAMAccountName of a deleted user to restore.

.EXAMPLE
    .\Enable-LabRecycleBin.ps1 -WhatIf

.EXAMPLE
    .\Enable-LabRecycleBin.ps1 -RestoreSamAccountName cclark

.NOTES
    Lab: win-lab-02-02-ou-delegation-gmsa. Validation status: static review.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [ValidatePattern('^([a-z0-9-]+\.)+[a-z]{2,}$')]
    [string]$ForestName = 'corp.example.com',

    [ValidatePattern('^[A-Za-z0-9._-]{1,20}$')]
    [string]$RestoreSamAccountName
)

#Requires -Modules ActiveDirectory
$ErrorActionPreference = 'Stop'

$feature = Get-ADOptionalFeature -Identity 'Recycle Bin Feature'
if (-not $feature.EnabledScopes) {
    if ($PSCmdlet.ShouldProcess($ForestName, 'Enable AD Recycle Bin (cannot be disabled)')) {
        Enable-ADOptionalFeature -Identity 'Recycle Bin Feature' -Scope ForestOrConfigurationSet -Target $ForestName -Confirm:$false
    }
}
else {
    Write-Verbose 'Recycle Bin already enabled.'
}

if ($RestoreSamAccountName) {
    $deleted = Get-ADObject -Filter "samAccountName -eq '$RestoreSamAccountName' -and isDeleted -eq `$true" `
        -IncludeDeletedObjects -Properties lastKnownParent, whenChanged
    if (-not $deleted) { throw "No deleted object with sAMAccountName $RestoreSamAccountName found." }
    $deleted | Select-Object Name, lastKnownParent, whenChanged | Format-List | Out-String | Write-Output
    if ($PSCmdlet.ShouldProcess($RestoreSamAccountName, "Restore to $($deleted.lastKnownParent)")) {
        $deleted | Restore-ADObject
    }
    Get-ADUser -Identity $RestoreSamAccountName -Properties MemberOf | Select-Object SamAccountName, DistinguishedName, MemberOf
}

Get-ADOptionalFeature -Identity 'Recycle Bin Feature' | Select-Object Name, EnabledScopes
