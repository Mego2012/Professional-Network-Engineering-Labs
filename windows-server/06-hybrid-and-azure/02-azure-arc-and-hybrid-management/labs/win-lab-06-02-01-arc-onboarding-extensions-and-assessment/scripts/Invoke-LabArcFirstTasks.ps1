<#
.SYNOPSIS
    Runs the first management tasks against the Arc-enabled server from Azure: Custom Script extension, update
    assessment, built-in Machine Configuration audit assignment and a status report.

.DESCRIPTION
    Tasks 4-6 of lab win-lab-06-02-01-arc-onboarding-extensions-and-assessment. Run on the admin PC or Cloud Shell.
    -Step selects the task so the learner can look at the portal between steps:
      Extension   CustomScriptExtension writes C:\ArcLab\hello.txt (no secret in settings)
      Assess      Invoke-AzConnectedAssessMachinePatch (on-demand assessment) and a summary
      Policy      assigns the built-in policy whose display name is given in -PolicyDisplayName at RG scope
      Report      machine status, extensions, policy compliance

.PARAMETER Step
    Extension | Assess | Policy | Report.

.PARAMETER MachineName
    Arc resource name. Default SRV-ARC01.

.PARAMETER ResourceGroupName
    Default rg-lab-arc.

.PARAMETER PolicyDisplayName
    Built-in Machine Configuration (audit) policy. The default is a built-in definition at the time of writing;
    if it is not found, search: Get-AzPolicyDefinition | ? { $_.Properties.Metadata.category -eq 'Guest Configuration' }.

.EXAMPLE
    .\Invoke-LabArcFirstTasks.ps1 -Step Extension -WhatIf

.NOTES
    Lab: win-lab-06-02-01-arc-onboarding-extensions-and-assessment. Validation status: static review - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateSet('Extension', 'Assess', 'Policy', 'Report')]
    [string]$Step,

    [ValidateNotNullOrEmpty()]
    [string]$MachineName = 'SRV-ARC01',

    [ValidateNotNullOrEmpty()]
    [string]$ResourceGroupName = 'rg-lab-arc',

    [ValidateNotNullOrEmpty()]
    [string]$PolicyDisplayName = 'Windows machines should meet requirements of the Azure compute security baseline'
)

$ErrorActionPreference = 'Stop'
$machine = Get-AzConnectedMachine -ResourceGroupName $ResourceGroupName -Name $MachineName
$rg = Get-AzResourceGroup -Name $ResourceGroupName

switch ($Step) {
    'Extension' {
        $cmd = 'powershell.exe -NoProfile -Command "New-Item -ItemType Directory -Path C:\ArcLab -Force | Out-Null; ' +
               'Set-Content C:\ArcLab\hello.txt (\"Written by CustomScriptExtension at \" + (Get-Date -Format o))"'
        if ($PSCmdlet.ShouldProcess($MachineName, 'Install CustomScriptExtension')) {
            New-AzConnectedMachineExtension -ResourceGroupName $ResourceGroupName -MachineName $MachineName -Location $machine.Location `
                -Name CustomScriptExtension -Publisher Microsoft.Compute -ExtensionType CustomScriptExtension `
                -Setting @{ commandToExecute = $cmd } | Select-Object Name, ProvisioningState
        }
    }
    'Assess' {
        if ($PSCmdlet.ShouldProcess($MachineName, 'Start on-demand update assessment')) {
            $r = Invoke-AzConnectedAssessMachinePatch -ResourceGroupName $ResourceGroupName -Name $MachineName
            $r | Select-Object Status, AssessmentActivityId, RebootPending, CriticalAndSecurityPatchCount, OtherPatchCount, StartDateTime
            $r.AvailablePatch | Select-Object -First 15 Name, KbId, Classification, RebootBehavior
        }
    }
    'Policy' {
        $def = Get-AzPolicyDefinition -Builtin | Where-Object { $_.Properties.DisplayName -eq $PolicyDisplayName -or $_.DisplayName -eq $PolicyDisplayName } | Select-Object -First 1
        if (-not $def) { throw "Built-in policy '$PolicyDisplayName' not found - see the help text for how to search." }
        if ($PSCmdlet.ShouldProcess($ResourceGroupName, "Assign '$PolicyDisplayName'")) {
            New-AzPolicyAssignment -Name 'lab-mc-baseline-audit' -DisplayName "LAB audit: $PolicyDisplayName" `
                -Scope $rg.ResourceId -PolicyDefinition $def | Select-Object Name, Scope
            Write-Output 'Compliance appears after the next evaluation (often 30 minutes or more). Start-AzPolicyComplianceScan -ResourceGroupName rg-lab-arc speeds it up.'
        }
    }
    'Report' {
        $machine | Select-Object Name, Status, AgentVersion, OSName, OSVersion, LastStatusChange
        Get-AzConnectedMachineExtension -ResourceGroupName $ResourceGroupName -MachineName $MachineName |
            Select-Object Name, Publisher, MachineExtensionType, TypeHandlerVersion, ProvisioningState
        Get-AzPolicyState -ResourceGroupName $ResourceGroupName -Filter "ResourceType eq 'Microsoft.HybridCompute/machines'" -ErrorAction SilentlyContinue |
            Select-Object PolicyAssignmentName, ComplianceState, Timestamp
    }
}
