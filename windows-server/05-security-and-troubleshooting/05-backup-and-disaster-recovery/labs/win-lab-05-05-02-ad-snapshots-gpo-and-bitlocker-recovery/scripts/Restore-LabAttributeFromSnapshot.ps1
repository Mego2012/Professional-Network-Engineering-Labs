<#
.SYNOPSIS
    Compares an object's attributes and group memberships with a mounted AD snapshot and restores them.

.DESCRIPTION
    Reads -Attribute of -Identity (a user) from the live directory and from the snapshot served by
    dsamain (-SnapshotServer, for example DC01:51389). Differences are listed; with -Restore the live
    values are replaced by the snapshot values (Set-ADUser -Replace / -Clear) and group memberships
    that exist in the snapshot but not live are added back. Memberships that exist only live are
    reported, never removed automatically. The Recycle Bin cannot do this: the object was not deleted,
    only modified. Supports -WhatIf and -Confirm.

.PARAMETER Identity
    sAMAccountName of the user.

.PARAMETER SnapshotServer
    host:port of the mounted snapshot. Default: DC01:51389.

.PARAMETER Attribute
    Attributes to compare. Default: description, title, department, manager, telephoneNumber, mail.

.PARAMETER Restore
    Apply the snapshot values.

.EXAMPLE
    .\Restore-LabAttributeFromSnapshot.ps1 -Identity bob

.EXAMPLE
    .\Restore-LabAttributeFromSnapshot.ps1 -Identity bob -Restore -WhatIf

.NOTES
    Lab: win-lab-05-05-02-ad-snapshots-gpo-and-bitlocker-recovery. Run on DC01 or SRV02 (RSAT) as an
    account allowed to modify the user. Mount the snapshot first with New-LabAdSnapshot.ps1 -Action Mount.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^[A-Za-z0-9._-]{1,20}$')]
    [string]$Identity,

    [Parameter()]
    [ValidatePattern('^[A-Za-z0-9.-]+:\d+$')]
    [string]$SnapshotServer = 'DC01:51389',

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string[]]$Attribute = @('description', 'title', 'department', 'manager', 'telephoneNumber', 'mail'),

    [Parameter()]
    [switch]$Restore
)

Import-Module -Name ActiveDirectory -ErrorAction Stop
try {
    $live = Get-ADUser -Identity $Identity -Properties ($Attribute + 'memberOf') -ErrorAction Stop
    $snap = Get-ADUser -Identity $Identity -Server $SnapshotServer -Properties ($Attribute + 'memberOf') -ErrorAction Stop

    foreach ($name in $Attribute) {
        $liveValue = "$($live.$name)"
        $snapValue = "$($snap.$name)"
        if ($liveValue -ne $snapValue) {
            [pscustomobject]@{ Kind = 'Attribute'; Name = $name; Live = $liveValue; Snapshot = $snapValue }
            if ($Restore -and $PSCmdlet.ShouldProcess("$Identity.$name", "Restore '$snapValue'")) {
                if ([string]::IsNullOrEmpty($snapValue)) { Set-ADUser -Identity $live -Clear $name }
                else { Set-ADUser -Identity $live -Replace @{ $name = $snap.$name } }
            }
        }
    }

    $missing = @($snap.memberOf | Where-Object { $live.memberOf -notcontains $_ })
    $extra = @($live.memberOf | Where-Object { $snap.memberOf -notcontains $_ })
    foreach ($group in $missing) {
        [pscustomobject]@{ Kind = 'Membership'; Name = ($group -split ',')[0] -replace '^CN='; Live = 'absent'; Snapshot = 'member' }
        if ($Restore -and $PSCmdlet.ShouldProcess($group, "Add $Identity back")) {
            Add-ADGroupMember -Identity $group -Members $live -ErrorAction Stop
        }
    }
    foreach ($group in $extra) {
        [pscustomobject]@{ Kind = 'Membership'; Name = ($group -split ',')[0] -replace '^CN='; Live = 'member'; Snapshot = 'absent (review manually)' }
    }
}
catch {
    Write-Error -Message "Snapshot comparison failed: $($_.Exception.Message)"
    exit 1
}
