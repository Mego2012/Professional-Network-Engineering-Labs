<#
.SYNOPSIS
    Restores deleted AD objects (an OU and its children, or single objects) from the Recycle Bin.

.DESCRIPTION
    Finds deleted objects whose last known parent matches the given OU (or whose name matches a
    pattern), restores the OU itself first so children have a live parent, then restores the
    children ordered by depth. Every action honours -WhatIf. Outputs one row per object.

.PARAMETER OrganizationalUnitName
    Name of a deleted OU to restore together with its contents (for example Sales).

.PARAMETER NamePattern
    Wildcard pattern for individual deleted objects (for example 'John Doe*').

.EXAMPLE
    .\Restore-LabDeletedObject.ps1 -OrganizationalUnitName Sales -WhatIf

.EXAMPLE
    .\Restore-LabDeletedObject.ps1 -NamePattern 'John Doe*'

.NOTES
    Lab: win-lab-05-05-ad-backup-and-restore. Requires the AD Recycle Bin and Domain Admin
    (or delegated) rights. Works only within the deleted object lifetime.
#>
[CmdletBinding(SupportsShouldProcess, DefaultParameterSetName = 'OU')]
param(
    [Parameter(Mandatory, ParameterSetName = 'OU')]
    [ValidatePattern('^[A-Za-z0-9 _-]{1,64}$')]
    [string]$OrganizationalUnitName,

    [Parameter(Mandatory, ParameterSetName = 'Name')]
    [ValidateNotNullOrEmpty()]
    [string]$NamePattern
)

try {
    Import-Module -Name ActiveDirectory -ErrorAction Stop
    $props = 'lastKnownParent', 'msDS-LastKnownRDN', 'whenChanged', 'objectClass'
    $restored = [System.Collections.Generic.List[object]]::new()

    if ($PSCmdlet.ParameterSetName -eq 'OU') {
        $ou = Get-ADObject -Filter "isDeleted -eq `$true -and objectClass -eq 'organizationalUnit' -and msDS-LastKnownRDN -eq '$OrganizationalUnitName'" `
            -IncludeDeletedObjects -Properties $props | Sort-Object -Property whenChanged -Descending | Select-Object -First 1
        if (-not $ou) { throw "No deleted OU named '$OrganizationalUnitName' found." }
        if ($PSCmdlet.ShouldProcess($ou.'msDS-LastKnownRDN', "Restore OU into $($ou.lastKnownParent)")) {
            Restore-ADObject -Identity $ou.ObjectGUID -ErrorAction Stop
        }
        $restored.Add([pscustomobject]@{ Name = $OrganizationalUnitName; Class = 'organizationalUnit'; Parent = $ou.lastKnownParent })

        # Children reference the OU by its restored DN; restore in passes until nothing remains (nested OUs).
        $ouDn = "OU=$OrganizationalUnitName,$($ou.lastKnownParent)"
        for ($pass = 1; $pass -le 5; $pass++) {
            $children = @(Get-ADObject -Filter 'isDeleted -eq $true' -IncludeDeletedObjects -Properties $props |
                    Where-Object -FilterScript { $_.lastKnownParent -like "*$ouDn" -and $_.lastKnownParent -notmatch '\\0ADEL:' })
            if ($children.Count -eq 0) { break }
            foreach ($child in $children) {
                if ($PSCmdlet.ShouldProcess($child.'msDS-LastKnownRDN', "Restore $($child.objectClass) into $($child.lastKnownParent)")) {
                    Restore-ADObject -Identity $child.ObjectGUID -ErrorAction Stop
                }
                $restored.Add([pscustomobject]@{ Name = $child.'msDS-LastKnownRDN'; Class = $child.objectClass; Parent = $child.lastKnownParent })
            }
            if ($WhatIfPreference) { break }
        }
    }
    else {
        $objects = Get-ADObject -Filter 'isDeleted -eq $true' -IncludeDeletedObjects -Properties $props |
            Where-Object -FilterScript { $_.'msDS-LastKnownRDN' -like $NamePattern }
        foreach ($obj in $objects) {
            if ($PSCmdlet.ShouldProcess($obj.'msDS-LastKnownRDN', "Restore into $($obj.lastKnownParent)")) {
                Restore-ADObject -Identity $obj.ObjectGUID -ErrorAction Stop
            }
            $restored.Add([pscustomobject]@{ Name = $obj.'msDS-LastKnownRDN'; Class = $obj.objectClass; Parent = $obj.lastKnownParent })
        }
    }
    $restored
}
catch {
    Write-Error -Message "Restore failed: $($_.Exception.Message)"
    exit 1
}
