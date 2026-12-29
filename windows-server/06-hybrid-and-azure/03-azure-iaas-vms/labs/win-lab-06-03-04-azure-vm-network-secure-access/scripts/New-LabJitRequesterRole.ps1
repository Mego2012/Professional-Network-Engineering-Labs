#Requires -Version 7.2
#Requires -Modules Az.Accounts, Az.Resources
<#
.SYNOPSIS
    Creates a least-privilege custom role that can only read VMs and request JIT access, and assigns it on the lab RG.

.DESCRIPTION
    The role contains the actions Microsoft documents for requesting JIT access: initiate the JIT policy, read JIT
    policies, read VMs, NICs and public IPs. It cannot change NSGs or JIT policies.
    -AssigneeObjectId is the object id of a test user or group in your Microsoft Entra tenant.

.EXAMPLE
    .\New-LabJitRequesterRole.ps1 -AssigneeObjectId 00000000-0000-0000-0000-000000000000 -WhatIf

.NOTES
    Lab: win-lab-06-03-04-azure-vm-network-secure-access. Static review only - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$ResourceGroupName = 'rg-lab-0603-04',
    [Parameter(Mandatory)][guid]$AssigneeObjectId,
    [string]$RoleName = 'Lab JIT Requester'
)

$ErrorActionPreference = 'Stop'
$subId = (Get-AzContext).Subscription.Id
$scope = "/subscriptions/$subId/resourceGroups/$ResourceGroupName"

$role = Get-AzRoleDefinition -Name $RoleName -ErrorAction SilentlyContinue
if (-not $role) {
    $role = [Microsoft.Azure.Commands.Resources.Models.Authorization.PSRoleDefinition]::new()
    $role.Name = $RoleName
    $role.Description = 'Lab only: request JIT VM access without permission to edit NSGs or JIT policies.'
    $role.IsCustom = $true
    $role.Actions = [System.Collections.Generic.List[string]]@(
        'Microsoft.Security/locations/jitNetworkAccessPolicies/initiate/action',
        'Microsoft.Security/locations/jitNetworkAccessPolicies/*/read',
        'Microsoft.Compute/virtualMachines/read',
        'Microsoft.Network/networkInterfaces/*/read',
        'Microsoft.Network/publicIPAddresses/read'
    )
    $role.AssignableScopes = [System.Collections.Generic.List[string]]@($scope)
    if ($PSCmdlet.ShouldProcess($RoleName, "Create custom role at $scope")) {
        $role = New-AzRoleDefinition -Role $role
    }
}
if ($PSCmdlet.ShouldProcess("$AssigneeObjectId", "Assign '$RoleName' on $scope")) {
    New-AzRoleAssignment -ObjectId $AssigneeObjectId -RoleDefinitionName $RoleName -Scope $scope | Out-Null
}
Get-AzRoleAssignment -Scope $scope -RoleDefinitionName $RoleName | Format-Table DisplayName, ObjectType, Scope
