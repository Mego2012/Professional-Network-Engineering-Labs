<#
.SYNOPSIS
    Corrects TS-WIN-002: restores the intended scope of the workstation baseline GPO.

.DESCRIPTION
    1. Redirects the default computer container to the Workstations OU (redircmp)
       so future domain joins land where the GPO is linked.
    2. Moves every computer account found in CN=Computers whose name matches the
       laptop/desktop naming pattern into the Workstations OU.
    3. Restores security filtering: Authenticated Users get Apply Group Policy
       (which includes Read, satisfying the MS16-072 requirement that computer
       accounts can read every user GPO), and the user group is removed.
    4. Lists the result for verification.

.PARAMETER GpoName
    GPO to repair.

.PARAMETER TargetOU
    Distinguished name of the OU where the GPO is linked.

.PARAMETER NamePattern
    Wildcard for workstation computer names.

.EXAMPLE
    .\Repair-GpoScope.ps1 -WhatIf

.NOTES
    Requires Domain Admin rights, GroupPolicy and ActiveDirectory modules.
    Static review; not executed on a lab host.
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [string]$GpoName = 'CORP-Workstation-Baseline',
    [string]$TargetOU = 'OU=Workstations,OU=Corp,DC=corp,DC=example,DC=com',
    [string]$NamePattern = 'LT-*',
    [string]$WrongFilterGroup = 'GG-Workstation-Admins'
)

Import-Module ActiveDirectory, GroupPolicy -ErrorAction Stop
$domainDn = (Get-ADDomain).DistinguishedName

if ($PSCmdlet.ShouldProcess($domainDn, "Redirect default computer container to $TargetOU")) {
    & redircmp.exe $TargetOU
}

$strays = Get-ADComputer -Filter "Name -like '$NamePattern'" -SearchBase "CN=Computers,$domainDn" -SearchScope OneLevel
foreach ($computer in $strays) {
    if ($PSCmdlet.ShouldProcess($computer.Name, "Move to $TargetOU")) {
        Move-ADObject -Identity $computer.DistinguishedName -TargetPath $TargetOU
    }
}

if ($PSCmdlet.ShouldProcess($GpoName, 'Restore Authenticated Users Apply; remove user-group filter')) {
    Set-GPPermission -Name $GpoName -TargetName 'Authenticated Users' -TargetType Group -PermissionLevel GpoApply | Out-Null
    Set-GPPermission -Name $GpoName -TargetName $WrongFilterGroup -TargetType Group -PermissionLevel None -Replace | Out-Null
}

Get-GPPermission -Name $GpoName -All | Select-Object Trustee, Permission
Get-GPInheritance -Target $TargetOU | Select-Object -ExpandProperty GpoLinks | Select-Object DisplayName, Enabled, Enforced
