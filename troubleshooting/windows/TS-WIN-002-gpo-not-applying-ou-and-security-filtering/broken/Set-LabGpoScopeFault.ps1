<#
.SYNOPSIS
    Reproduces TS-WIN-002: breaks the scope of the workstation baseline GPO.

.DESCRIPTION
    Lab-only fault injection with two independent faults:
      1. Moves the given laptop computer accounts back to the default
         CN=Computers container, where no GPO can be linked.
      2. Replaces the GPO's security filtering: removes Authenticated Users and
         grants Apply Group Policy to a user group only, so computer objects can
         neither read nor apply the GPO.

.PARAMETER GpoName
    Name of the GPO to break.

.PARAMETER ComputerName
    Laptop computer accounts to move to CN=Computers.

.PARAMETER FilterGroup
    User group that wrongly receives Apply Group Policy.

.EXAMPLE
    .\Set-LabGpoScopeFault.ps1 -ComputerName LT-0141, LT-0142 -WhatIf

.NOTES
    Requires GroupPolicy and ActiveDirectory modules. Isolated lab only.
    Static review; not executed on a lab host.
#>
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param(
    [string]$GpoName = 'CORP-Workstation-Baseline',
    [string[]]$ComputerName = @('LT-0141', 'LT-0142'),
    [string]$FilterGroup = 'GG-Workstation-Admins'
)

Import-Module ActiveDirectory, GroupPolicy -ErrorAction Stop
$domainDn = (Get-ADDomain).DistinguishedName
$computersContainer = "CN=Computers,$domainDn"

foreach ($name in $ComputerName) {
    $computer = Get-ADComputer -Identity $name
    if ($PSCmdlet.ShouldProcess($computer.DistinguishedName, "Move to $computersContainer")) {
        Move-ADObject -Identity $computer.DistinguishedName -TargetPath $computersContainer
    }
}

if ($PSCmdlet.ShouldProcess($GpoName, "Filter to $FilterGroup and remove Authenticated Users")) {
    Set-GPPermission -Name $GpoName -TargetName $FilterGroup -TargetType Group -PermissionLevel GpoApply | Out-Null
    Set-GPPermission -Name $GpoName -TargetName 'Authenticated Users' -TargetType Group -PermissionLevel None -Replace | Out-Null
}
