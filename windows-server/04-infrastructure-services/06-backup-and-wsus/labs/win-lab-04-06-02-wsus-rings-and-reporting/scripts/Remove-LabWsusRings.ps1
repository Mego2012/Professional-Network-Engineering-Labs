#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Removes the ring rule and the production approvals created by lab win-lab-04-06-02-wsus-rings-and-reporting.

.DESCRIPTION
    - Deletes automatic approval rule 'Ring0-Pilot-Security'.
    - With -RemoveProductionApprovals: removes every Install approval for Servers-Production
      (the updates become Not approved for that group).
    - Deletes the report folder.
    Computer groups are kept because the fundamentals lab GPOs point to them.

.PARAMETER RemoveProductionApprovals
    Also remove approvals for Servers-Production.

.PARAMETER ReportFolder
    Default C:\Reports\WSUS.

.EXAMPLE
    .\Remove-LabWsusRings.ps1 -RemoveProductionApprovals -WhatIf

.NOTES
    Lab: win-lab-04-06-02-wsus-rings-and-reporting. Static review only - not executed.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [switch]$RemoveProductionApprovals,
    [ValidatePattern('^[A-Za-z]:\\')][string]$ReportFolder = 'C:\Reports\WSUS'
)

$ErrorActionPreference = 'Stop'
Import-Module UpdateServices
$wsus = Get-WsusServer

$rule = $wsus.GetInstallApprovalRules() | Where-Object Name -eq 'Ring0-Pilot-Security'
if ($rule -and $PSCmdlet.ShouldProcess($rule.Name, 'Delete automatic approval rule')) {
    $wsus.DeleteInstallApprovalRule($rule.Id)
}

if ($RemoveProductionApprovals) {
    $prod = $wsus.GetComputerTargetGroups() | Where-Object Name -eq 'Servers-Production'
    foreach ($u in (Get-WsusUpdate -Approval Approved -Status Any | ForEach-Object { $_.Update })) {
        foreach ($a in ($u.GetUpdateApprovals($prod) | Where-Object Action -eq 'Install')) {
            if ($PSCmdlet.ShouldProcess($u.Title, 'Remove Servers-Production approval')) { $a.Delete() }
        }
    }
}

if ((Test-Path $ReportFolder) -and $PSCmdlet.ShouldProcess($ReportFolder, 'Delete reports')) {
    Remove-Item -Path $ReportFolder -Recurse -Force
}
