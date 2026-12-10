#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Implements update rings on SRV-WSUS01: automatic approval rules with deadlines and promotion to production.

.DESCRIPTION
    Uses the UpdateServices module and the WSUS administration API (Microsoft.UpdateServices.Administration).
      - Makes sure groups Servers-Pilot, Servers-Production and Workstations exist (client-side targeting).
      - Creates/updates automatic approval rule 'Ring0-Pilot-Security': Critical + Security updates,
        products of -Product, approved for Servers-Pilot and Workstations with a deadline of
        -PilotDeadlineDays days at 03:00.
      - With -PromoteToProduction: approves for Servers-Production every update that is approved for
        Servers-Pilot, was approved there at least -SoakDays days ago and has no failed installation in
        the pilot group, with a deadline of -ProductionDeadlineDays days.
    WSUS is deprecated (no new features since September 2024) but supported; see the module README for
    Azure Update Manager.

.PARAMETER Product
    Product titles for the rule. Default 'Windows Server 2022', 'Windows 11'.

.PARAMETER PilotDeadlineDays
    Deadline offset for ring 0. Default 3.

.PARAMETER PromoteToProduction
    Approve soaked pilot updates for Servers-Production.

.PARAMETER SoakDays
    Minimum age of the pilot approval before promotion. Default 7.

.PARAMETER ProductionDeadlineDays
    Deadline for production approvals. Default 5.

.EXAMPLE
    .\Set-LabWsusRings.ps1 -WhatIf
.EXAMPLE
    .\Set-LabWsusRings.ps1 -PromoteToProduction -SoakDays 0 -WhatIf

.NOTES
    Lab: win-lab-04-06-02-wsus-rings-and-reporting. Static review only - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string[]]$Product = @('Windows Server 2022', 'Windows 11'),
    [ValidateRange(0, 30)][int]$PilotDeadlineDays = 3,
    [switch]$PromoteToProduction,
    [ValidateRange(0, 60)][int]$SoakDays = 7,
    [ValidateRange(0, 30)][int]$ProductionDeadlineDays = 5
)

$ErrorActionPreference = 'Stop'
Import-Module UpdateServices
$wsus = Get-WsusServer
$ns = 'Microsoft.UpdateServices.Administration'

# Groups (flat, as created in lab win-lab-04-06-wsus-and-backup)
$all = $wsus.GetComputerTargetGroups()
foreach ($g in 'Servers-Pilot', 'Servers-Production', 'Workstations') {
    if (-not ($all | Where-Object Name -eq $g) -and $PSCmdlet.ShouldProcess($g, 'Create computer group')) {
        $wsus.CreateComputerTargetGroup($g) | Out-Null
    }
}
$all = $wsus.GetComputerTargetGroups()
$pilot = $all | Where-Object { $_.Name -in 'Servers-Pilot', 'Workstations' }
$prod = $all | Where-Object Name -eq 'Servers-Production'

# Ring 0 rule
$ruleName = 'Ring0-Pilot-Security'
$rule = $wsus.GetInstallApprovalRules() | Where-Object Name -eq $ruleName
if ($PSCmdlet.ShouldProcess($ruleName, "Critical+Security for $($Product -join ', ') -> pilot groups, deadline +$PilotDeadlineDays d")) {
    if (-not $rule) { $rule = $wsus.CreateInstallApprovalRule($ruleName) }

    $classes = New-Object "$ns.UpdateClassificationCollection"
    $wsus.GetUpdateClassifications() | Where-Object { $_.Title -in 'Critical Updates', 'Security Updates' } |
        ForEach-Object { [void]$classes.Add($_) }
    $rule.SetUpdateClassifications($classes)

    $cats = New-Object "$ns.UpdateCategoryCollection"
    $wsus.GetUpdateCategories() | Where-Object { $_.Title -in $Product } | ForEach-Object { [void]$cats.Add($_) }
    $rule.SetCategories($cats)

    $groups = New-Object "$ns.ComputerTargetGroupCollection"
    $pilot | ForEach-Object { [void]$groups.Add($_) }
    $rule.SetComputerTargetGroups($groups)

    $deadline = New-Object "$ns.AutomaticUpdateApprovalDeadline"
    $deadline.DayOffset = $PilotDeadlineDays
    $deadline.MinutesAfterMidnight = 180
    $rule.Deadline = $deadline
    $rule.Enabled = $true
    $rule.Save()
    $rule.ApplyRule()            # also approves matching updates that are already synchronized
}

if ($PromoteToProduction) {
    $pilotServers = $all | Where-Object Name -eq 'Servers-Pilot'
    $cutoff = (Get-Date).AddDays(-$SoakDays)
    $candidates = Get-WsusUpdate -Approval Approved -Status Any | ForEach-Object { $_.Update } | Where-Object {
        $u = $_
        $pa = $u.GetUpdateApprovals($pilotServers) | Where-Object Action -eq 'Install'
        $pa -and $pa.CreationDate -le $cutoff -and -not ($u.GetUpdateApprovals($prod) | Where-Object Action -eq 'Install')
    }
    foreach ($u in $candidates) {
        $failed = $u.GetSummaryForComputerTargetGroup($pilotServers).FailedCount
        if ($failed -gt 0) { Write-Warning "Skipped (failed in pilot): $($u.Title)"; continue }
        if ($PSCmdlet.ShouldProcess($u.Title, "Approve Install for Servers-Production, deadline +$ProductionDeadlineDays d")) {
            [void]$u.Approve([Microsoft.UpdateServices.Administration.UpdateApprovalAction]::Install, $prod,
                (Get-Date).Date.AddDays($ProductionDeadlineDays).AddHours(3))
        }
    }
}

$wsus.GetInstallApprovalRules() | Format-Table Name, Enabled, @{ n = 'DeadlineDays'; e = { $_.Deadline.DayOffset } }
