<#
.SYNOPSIS
    Checks prerequisites and enables the Active Directory Recycle Bin.

.DESCRIPTION
    Verifies that the forest functional level is Windows Server 2008 R2 or higher, reports the
    tombstone and deleted-object lifetimes and enables the Recycle Bin optional feature.
    Enabling is IRREVERSIBLE, so ConfirmImpact is High and -WhatIf is supported.

.PARAMETER ForestName
    DNS name of the forest root domain.

.EXAMPLE
    .\Enable-LabAdRecycleBin.ps1 -ForestName corp.example.com -WhatIf

.NOTES
    Lab: win-lab-05-05-ad-backup-and-restore. Run as Enterprise Admin on DC01 (domain naming master).
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$')]
    [string]$ForestName
)

try {
    Import-Module -Name ActiveDirectory -ErrorAction Stop
    $forest = Get-ADForest -Identity $ForestName -ErrorAction Stop
    $levels = @('Windows2000Forest', 'Windows2003InterimForest', 'Windows2003Forest', 'Windows2008Forest')
    if ($levels -contains $forest.ForestMode.ToString()) {
        throw "Forest functional level $($forest.ForestMode) is below Windows2008R2Forest."
    }

    $configNC = (Get-ADRootDSE).configurationNamingContext
    $dsService = Get-ADObject -Identity "CN=Directory Service,CN=Windows NT,CN=Services,$configNC" `
        -Properties tombstoneLifetime, 'msDS-deletedObjectLifetime'
    $tsl = if ($dsService.tombstoneLifetime) { $dsService.tombstoneLifetime } else { 60 }
    $dol = if ($dsService.'msDS-deletedObjectLifetime') { $dsService.'msDS-deletedObjectLifetime' } else { $tsl }
    Write-Verbose -Message "Tombstone lifetime: $tsl days; deleted object lifetime: $dol days"

    $feature = Get-ADOptionalFeature -Identity 'Recycle Bin Feature'
    if ($feature.EnabledScopes.Count -gt 0) {
        Write-Output -InputObject 'AD Recycle Bin is already enabled.'
    }
    elseif ($PSCmdlet.ShouldProcess($ForestName, 'Enable AD Recycle Bin (irreversible)')) {
        Enable-ADOptionalFeature -Identity 'Recycle Bin Feature' -Scope ForestOrConfigurationSet `
            -Target $ForestName -Confirm:$false -ErrorAction Stop
        Write-Output -InputObject 'AD Recycle Bin enabled. Allow replication to all DCs before relying on it.'
    }

    [pscustomobject]@{
        Forest                   = $forest.Name
        ForestMode               = $forest.ForestMode
        TombstoneLifetimeDays    = $tsl
        DeletedObjectLifetimeDays = $dol
        RecycleBinEnabled        = ((Get-ADOptionalFeature -Identity 'Recycle Bin Feature').EnabledScopes.Count -gt 0)
    }
}
catch {
    Write-Error -Message "Recycle Bin check/enable failed: $($_.Exception.Message)"
    exit 1
}
