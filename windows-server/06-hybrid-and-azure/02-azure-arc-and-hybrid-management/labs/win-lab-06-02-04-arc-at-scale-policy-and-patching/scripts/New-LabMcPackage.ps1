<#
.SYNOPSIS
    Builds, tests, publishes and assigns a custom Machine Configuration package that keeps SMBv1 server disabled.

.DESCRIPTION
    Task 4 of lab win-lab-06-02-04-arc-at-scale-policy-and-patching. Run in PowerShell 7 on a Windows admin PC with
    the modules GuestConfiguration, PSDesiredStateConfiguration 2.0.7 and PSDscResources installed:
        Install-Module GuestConfiguration, PSDscResources -Scope CurrentUser
        Install-Module PSDesiredStateConfiguration -RequiredVersion 2.0.7 -Scope CurrentUser
      -Step Build    compiles the DSC configuration to a MOF and creates LabSmb1Off.zip (Type AuditAndSet)
      -Step Test     tests the package locally on this machine (read-only: Get-GuestConfigurationPackageComplianceStatus)
      -Step Publish  uploads the zip to a new storage account (private container, SAS valid 7 days), creates the policy
                     definition (ApplyAndAutoCorrect), assigns it at RG scope with an identity and starts remediation

.PARAMETER Step
    Build | Test | Publish.

.EXAMPLE
    .\New-LabMcPackage.ps1 -Step Build

.NOTES
    Lab: win-lab-06-02-04-arc-at-scale-policy-and-patching. Validation status: static review - not executed.
    SAS-based content URIs are the classic pattern; newer releases also support managed-identity access to the
    package - check the current Machine Configuration documentation before using this in production.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateSet('Build', 'Test', 'Publish')]
    [string]$Step,

    [ValidateNotNullOrEmpty()]
    [string]$ResourceGroupName = 'rg-lab-arc-scale',

    [ValidateNotNullOrEmpty()]
    [string]$Location = 'westeurope',

    [ValidateNotNullOrEmpty()]
    [string]$WorkFolder = (Join-Path ([IO.Path]::GetTempPath()) 'LabSmb1Off')
)

$ErrorActionPreference = 'Stop'
$name = 'LabSmb1Off'
$zip = Join-Path $WorkFolder "$name.zip"

switch ($Step) {
    'Build' {
        $null = New-Item -ItemType Directory -Path $WorkFolder -Force
        Configuration LabSmb1Off {
            Import-DscResource -ModuleName PSDscResources -Name Registry
            Node localhost {
                Registry Smb1ServerOff {
                    Key       = 'HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters'
                    ValueName = 'SMB1'
                    ValueType = 'Dword'
                    ValueData = '0'
                    Ensure    = 'Present'
                    Force     = $true
                }
            }
        }
        $null = LabSmb1Off -OutputPath $WorkFolder
        if ($PSCmdlet.ShouldProcess($zip, 'Create Machine Configuration package (AuditAndSet)')) {
            New-GuestConfigurationPackage -Name $name -Configuration (Join-Path $WorkFolder 'localhost.mof') `
                -Type AuditAndSet -Path $WorkFolder -Force | Select-Object Name, Path
        }
    }
    'Test' {
        Get-GuestConfigurationPackageComplianceStatus -Path $zip | Select-Object complianceStatus -ExpandProperty resources |
            Select-Object complianceStatus, resourceId, @{ n = 'Reasons'; e = { $_.reasons.phrase -join '; ' } }
    }
    'Publish' {
        $rg = Get-AzResourceGroup -Name $ResourceGroupName
        $saName = ('stlabmc' + (Get-Random -Maximum 99999)).ToLower()
        if (-not $PSCmdlet.ShouldProcess($ResourceGroupName, 'Upload package, create policy, assign and remediate')) { return }
        $sa = New-AzStorageAccount -ResourceGroupName $ResourceGroupName -Name $saName -Location $Location -SkuName Standard_LRS `
            -Kind StorageV2 -AllowBlobPublicAccess $false -MinimumTlsVersion TLS1_2
        $null = New-AzStorageContainer -Name 'machine-configuration' -Context $sa.Context -Permission Off
        $null = Set-AzStorageBlobContent -File $zip -Container 'machine-configuration' -Blob "$name.zip" -Context $sa.Context -Force
        $uri = New-AzStorageBlobSASToken -Container 'machine-configuration' -Blob "$name.zip" -Context $sa.Context `
            -Permission r -ExpiryTime (Get-Date).AddDays(7) -FullUri

        $policyFolder = Join-Path $WorkFolder 'policy'
        $policy = New-GuestConfigurationPolicy -PolicyId ([guid]::NewGuid()) -ContentUri $uri -DisplayName 'LAB: SMBv1 server must stay disabled' `
            -Description 'Lab 06-02-04 custom Machine Configuration package' -Path $policyFolder -Platform Windows `
            -PolicyVersion 1.0.0 -Mode ApplyAndAutoCorrect
        $def = New-AzPolicyDefinition -Name 'lab-mc-smb1-off' -Policy $policy.Path
        $a = New-AzPolicyAssignment -Name 'lab-mc-smb1-off' -DisplayName 'LAB: SMBv1 server must stay disabled' -Scope $rg.ResourceId `
            -PolicyDefinition $def -IdentityType SystemAssigned -Location $Location
        $roleIds = $def.Properties.PolicyRule.then.details.roleDefinitionIds
        if (-not $roleIds) { $roleIds = $def.PolicyRule.then.details.roleDefinitionIds }
        $principal = if ($a.Identity.PrincipalId) { $a.Identity.PrincipalId } else { $a.IdentityPrincipalId }
        Start-Sleep -Seconds 20
        foreach ($id in $roleIds) { $null = New-AzRoleAssignment -ObjectId $principal -RoleDefinitionId (($id -split '/')[-1]) -Scope $rg.ResourceId }
        Start-Sleep -Seconds 30
        Start-AzPolicyRemediation -Name 'lab-mc-smb1-off-remediation' -PolicyAssignmentId $a.Id -ResourceGroupName $ResourceGroupName |
            Select-Object Name, ProvisioningState
    }
}
