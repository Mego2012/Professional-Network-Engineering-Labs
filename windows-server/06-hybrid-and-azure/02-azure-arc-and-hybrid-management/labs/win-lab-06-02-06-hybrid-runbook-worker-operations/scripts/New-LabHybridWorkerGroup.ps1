<#
.SYNOPSIS
    Creates hybrid worker group hwg-lab in aa-lab-ops, registers the Arc server SRV-ARC01 as an extension-based worker,
    and stores the AD reader credential as an Automation credential asset.

.DESCRIPTION
    Task 1-2 of lab win-lab-06-02-06-hybrid-runbook-worker-operations. Run on the admin PC.
      -Step Group       credential asset LabAdReader (Get-Credential), worker group hwg-lab
      -Step Worker      registers the Arc machine in the group and installs HybridWorkerForWindows with the account's
                        hybrid service URL
      -Step Report      group, workers, extension state

.PARAMETER Step
    Group | Worker | Report.

.EXAMPLE
    .\New-LabHybridWorkerGroup.ps1 -Step Group -WhatIf

.NOTES
    Lab: win-lab-06-02-06-hybrid-runbook-worker-operations. Validation status: static review - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateSet('Group', 'Worker', 'Report')]
    [string]$Step,

    [ValidateNotNullOrEmpty()]
    [string]$AutomationResourceGroup = 'rg-lab-automation',

    [ValidateNotNullOrEmpty()]
    [string]$AccountName = 'aa-lab-ops',

    [ValidateNotNullOrEmpty()]
    [string]$ArcResourceGroup = 'rg-lab-arc',

    [ValidateNotNullOrEmpty()]
    [string]$MachineName = 'SRV-ARC01',

    [ValidateNotNullOrEmpty()]
    [string]$GroupName = 'hwg-lab'
)

$ErrorActionPreference = 'Stop'
$common = @{ ResourceGroupName = $AutomationResourceGroup; AutomationAccountName = $AccountName }

switch ($Step) {
    'Group' {
        if ($PSCmdlet.ShouldProcess('LabAdReader', 'Create Automation credential asset')) {
            $cred = Get-Credential -Message 'CORP\svc-aa-reader (read-only AD account for the runbook)'
            if (Get-AzAutomationCredential @common -Name LabAdReader -ErrorAction SilentlyContinue) {
                $null = Set-AzAutomationCredential @common -Name LabAdReader -Value $cred
            } else {
                $null = New-AzAutomationCredential @common -Name LabAdReader -Value $cred -Description 'Lab 06-02-06 AD read account'
            }
        }
        if ($PSCmdlet.ShouldProcess($GroupName, 'Create hybrid worker group')) {
            New-AzAutomationHybridRunbookWorkerGroup @common -Name $GroupName | Select-Object Name, GroupType
        }
    }
    'Worker' {
        $machine = Get-AzConnectedMachine -ResourceGroupName $ArcResourceGroup -Name $MachineName
        $aa = Get-AzAutomationAccount -ResourceGroupName $AutomationResourceGroup -Name $AccountName
        $aaId = "/subscriptions/$((Get-AzContext).Subscription.Id)/resourceGroups/$AutomationResourceGroup/providers/Microsoft.Automation/automationAccounts/$($aa.AutomationAccountName)"
        $hybridUrl = ((Invoke-AzRestMethod -Path "$aaId`?api-version=2021-06-22" -Method GET).Content | ConvertFrom-Json).properties.automationHybridServiceUrl
        if (-not $hybridUrl) { throw 'Could not read automationHybridServiceUrl from the Automation account.' }
        if ($PSCmdlet.ShouldProcess($MachineName, "Register in $GroupName and install HybridWorkerForWindows")) {
            $null = New-AzAutomationHybridRunbookWorker @common -HybridRunbookWorkerGroupName $GroupName -Name ([guid]::NewGuid()) -VmResourceId $machine.Id
            New-AzConnectedMachineExtension -ResourceGroupName $ArcResourceGroup -MachineName $MachineName -Location $machine.Location `
                -Name HybridWorkerExtension -Publisher Microsoft.Azure.Automation.HybridWorker -ExtensionType HybridWorkerForWindows `
                -Setting @{ AutomationAccountURL = $hybridUrl } -EnableAutomaticUpgrade |
                Select-Object Name, ProvisioningState
        }
    }
    'Report' {
        Get-AzAutomationHybridRunbookWorkerGroup @common -Name $GroupName | Select-Object Name, GroupType, Credential
        Get-AzAutomationHybridRunbookWorker @common -HybridRunbookWorkerGroupName $GroupName |
            Select-Object WorkerName, WorkerType, LastSeenDateTime, VMResourceId
        Get-AzConnectedMachineExtension -ResourceGroupName $ArcResourceGroup -MachineName $MachineName -Name HybridWorkerExtension -ErrorAction SilentlyContinue |
            Select-Object Name, TypeHandlerVersion, ProvisioningState
    }
}
