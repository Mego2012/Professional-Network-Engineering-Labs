<#
.SYNOPSIS
    Creates the weekly maintenance configuration for Wave1 servers and assigns machines, or reports patch history.

.DESCRIPTION
    Task 5 of lab win-lab-06-02-04-arc-at-scale-policy-and-patching. Run on the admin PC.
      -Step Create   maintenance configuration mc-lab-wave1 (InGuestPatch, Saturday 22:00 local zone, 3 h, Critical +
                     Security, reboot IfRequired)
      -Step Assign   static assignment of every Arc machine in the RG tagged PatchGroup=<PatchGroup> (the dynamic scope
                     is created in the portal - see the lab README)
      -Step Report   assignments and the last installation runs from Azure Resource Graph (needs Az.ResourceGraph)

.PARAMETER Step
    Create | Assign | Report.

.PARAMETER FirstWindow
    Start of the first window. Default: next Saturday 22:00.

.EXAMPLE
    .\New-LabPatchSchedule.ps1 -Step Create -WhatIf

.NOTES
    Lab: win-lab-06-02-04-arc-at-scale-policy-and-patching. Validation status: static review - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateSet('Create', 'Assign', 'Report')]
    [string]$Step,

    [ValidateNotNullOrEmpty()]
    [string]$ResourceGroupName = 'rg-lab-arc-scale',

    [ValidateNotNullOrEmpty()]
    [string]$Location = 'westeurope',

    [ValidateNotNullOrEmpty()]
    [string]$PatchGroup = 'Wave1',

    [datetime]$FirstWindow = ((Get-Date).Date.AddDays((6 - [int](Get-Date).DayOfWeek + 7) % 7).AddHours(22))
)

$ErrorActionPreference = 'Stop'
$mcName = 'mc-lab-wave1'

switch ($Step) {
    'Create' {
        if ($PSCmdlet.ShouldProcess($mcName, "Create InGuestPatch maintenance configuration starting $FirstWindow")) {
            New-AzMaintenanceConfiguration -ResourceGroupName $ResourceGroupName -Name $mcName -Location $Location `
                -MaintenanceScope InGuestPatch -Visibility Custom -StartDateTime $FirstWindow.ToString('yyyy-MM-dd HH:mm') `
                -TimeZone ([TimeZoneInfo]::Local.Id) -Duration '03:00' -RecurEvery 'Week Saturday' `
                -ExtensionProperty @{ InGuestPatchMode = 'User' } -InstallPatchRebootSetting IfRequired `
                -WindowParameterClassificationToInclude 'Critical', 'Security' -Tag @{ Lab = 'win-lab-06-02-04' } |
                Select-Object Name, MaintenanceScope, StartDateTime, RecurEvery
        }
    }
    'Assign' {
        $mc = Get-AzMaintenanceConfiguration -ResourceGroupName $ResourceGroupName -Name $mcName
        $machines = Get-AzConnectedMachine -ResourceGroupName $ResourceGroupName | Where-Object { $_.Tag['PatchGroup'] -eq $PatchGroup }
        foreach ($m in $machines) {
            if ($PSCmdlet.ShouldProcess($m.Name, "Assign $mcName")) {
                New-AzConfigurationAssignment -ResourceGroupName $ResourceGroupName -Location $Location -ResourceName $m.Name `
                    -ResourceType machines -ProviderName Microsoft.HybridCompute -ConfigurationAssignmentName "$mcName-$($m.Name)" `
                    -MaintenanceConfigurationId $mc.Id | Select-Object Name, ResourceId
            }
        }
        if (-not $machines) { Write-Warning "No machine in $ResourceGroupName has the tag PatchGroup=$PatchGroup." }
    }
    'Report' {
        $q = @"
patchinstallationresources
| where type =~ 'microsoft.hybridcompute/machines/patchinstallationresults'
| where resourceGroup =~ '$ResourceGroupName'
| project machine = tostring(split(id, '/')[8]), status = properties.status, start = properties.startDateTime,
          installed = properties.installedPatchCount, failed = properties.failedPatchCount, by = properties.startedBy
| order by tostring(start) desc
"@
        Search-AzGraph -Query $q -First 20
    }
}
