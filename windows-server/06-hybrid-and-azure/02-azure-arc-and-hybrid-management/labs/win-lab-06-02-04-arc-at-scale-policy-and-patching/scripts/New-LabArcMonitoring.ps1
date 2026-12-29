<#
.SYNOPSIS
    Deploys Azure Monitor Agent to the Arc servers through Azure Policy (DeployIfNotExists + remediation) and
    associates a data collection rule.

.DESCRIPTION
    Task 3 of lab win-lab-06-02-04-arc-at-scale-policy-and-patching. Run on the admin PC.
      -Step Workspace    Log Analytics workspace law-lab-arc (PerGB2018, 30 days) and DCR dcr-lab-windows-events
      -Step Policy       assigns the built-in AMA policy for Windows Arc machines at RG scope with a system-assigned
                         identity, grants that identity the roles listed in the definition, starts a remediation task
      -Step Associate    associates the DCR with every Arc machine in the resource group
      -Step Report       extension state per machine and the policy compliance

.PARAMETER Step
    Workspace | Policy | Associate | Report.

.PARAMETER AmaPolicyDisplayName
    Built-in definition at the time of writing. If not found, search the 'Monitoring' category for 'Azure Monitor Agent' and 'Arc'.

.EXAMPLE
    .\New-LabArcMonitoring.ps1 -Step Workspace -WhatIf

.NOTES
    Lab: win-lab-06-02-04-arc-at-scale-policy-and-patching. Validation status: static review - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateSet('Workspace', 'Policy', 'Associate', 'Report')]
    [string]$Step,

    [ValidateNotNullOrEmpty()]
    [string]$ResourceGroupName = 'rg-lab-arc-scale',

    [ValidateNotNullOrEmpty()]
    [string]$Location = 'westeurope',

    [ValidateNotNullOrEmpty()]
    [string]$AmaPolicyDisplayName = 'Configure Windows Arc-enabled machines to run Azure Monitor Agent'
)

$ErrorActionPreference = 'Stop'
$rg = Get-AzResourceGroup -Name $ResourceGroupName
$dcrName = 'dcr-lab-windows-events'

function Grant-LabPolicyIdentityRole {
    param($Assignment, $Definition, [string]$Scope)
    $ids = $Definition.Properties.PolicyRule.then.details.roleDefinitionIds
    if (-not $ids) { $ids = $Definition.PolicyRule.then.details.roleDefinitionIds }
    $principal = if ($Assignment.Identity.PrincipalId) { $Assignment.Identity.PrincipalId } else { $Assignment.IdentityPrincipalId }
    foreach ($id in $ids) {
        $roleId = ($id -split '/')[-1]
        for ($i = 1; $i -le 6; $i++) {
            try { $null = New-AzRoleAssignment -ObjectId $principal -RoleDefinitionId $roleId -Scope $Scope -ErrorAction Stop; break }
            catch { if ($_.Exception.Message -match 'already exists') { break }; Start-Sleep -Seconds 10 }
        }
    }
}

switch ($Step) {
    'Workspace' {
        if ($PSCmdlet.ShouldProcess('law-lab-arc', 'Create Log Analytics workspace (30-day retention)')) {
            $law = New-AzOperationalInsightsWorkspace -ResourceGroupName $ResourceGroupName -Name 'law-lab-arc' -Location $Location -Sku PerGB2018 -RetentionInDays 30
        }
        if ($PSCmdlet.ShouldProcess($dcrName, 'Create data collection rule')) {
            $json = (Get-Content (Join-Path $PSScriptRoot 'dcr-lab-windows-events.json') -Raw).
                Replace('__WORKSPACE_RESOURCE_ID__', $law.ResourceId).Replace('"westeurope"', "`"$Location`"")
            $tmp = Join-Path ([IO.Path]::GetTempPath()) 'dcr-lab.json'
            Set-Content -Path $tmp -Value $json -Encoding UTF8
            New-AzDataCollectionRule -Name $dcrName -ResourceGroupName $ResourceGroupName -JsonFilePath $tmp | Select-Object Name, Location
            Remove-Item $tmp
        }
    }
    'Policy' {
        $def = Get-AzPolicyDefinition -Builtin | Where-Object { $_.Properties.DisplayName -eq $AmaPolicyDisplayName -or $_.DisplayName -eq $AmaPolicyDisplayName } | Select-Object -First 1
        if (-not $def) { throw "Built-in policy '$AmaPolicyDisplayName' not found." }
        if ($PSCmdlet.ShouldProcess($ResourceGroupName, "Assign '$AmaPolicyDisplayName' with identity and remediate")) {
            $a = New-AzPolicyAssignment -Name 'lab-ama-arc' -DisplayName "LAB deploy: $AmaPolicyDisplayName" -Scope $rg.ResourceId `
                -PolicyDefinition $def -IdentityType SystemAssigned -Location $Location
            Grant-LabPolicyIdentityRole -Assignment $a -Definition $def -Scope $rg.ResourceId
            Start-Sleep -Seconds 30
            Start-AzPolicyRemediation -Name 'lab-ama-arc-remediation' -PolicyAssignmentId $a.Id -ResourceGroupName $ResourceGroupName |
                Select-Object Name, ProvisioningState
        }
    }
    'Associate' {
        $dcr = Get-AzDataCollectionRule -ResourceGroupName $ResourceGroupName -Name $dcrName
        foreach ($m in Get-AzConnectedMachine -ResourceGroupName $ResourceGroupName) {
            if ($PSCmdlet.ShouldProcess($m.Name, "Associate $dcrName")) {
                New-AzDataCollectionRuleAssociation -AssociationName "dcra-$($m.Name)" -ResourceUri $m.Id -DataCollectionRuleId $dcr.Id |
                    Select-Object Name
            }
        }
    }
    'Report' {
        foreach ($m in Get-AzConnectedMachine -ResourceGroupName $ResourceGroupName) {
            $ama = Get-AzConnectedMachineExtension -ResourceGroupName $ResourceGroupName -MachineName $m.Name -Name AzureMonitorWindowsAgent -ErrorAction SilentlyContinue
            $dcra = Get-AzDataCollectionRuleAssociation -ResourceUri $m.Id -ErrorAction SilentlyContinue
            [pscustomobject]@{ Machine = $m.Name; Status = $m.Status; AMA = if ($ama) { $ama.ProvisioningState } else { '<missing>' }; DcrAssociations = @($dcra).Count }
        }
    }
}
