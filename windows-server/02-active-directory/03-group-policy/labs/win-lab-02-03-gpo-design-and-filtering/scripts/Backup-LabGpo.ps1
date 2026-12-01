<#
.SYNOPSIS
    Backs up all GPOs, exports their links and HTML reports, and prunes old backups.

.DESCRIPTION
    Implements Task 7 of lab win-lab-02-03-gpo-design-and-filtering. Run on DC01 (or any
    host with GPMC) as a Domain Admin. Creates a timestamped folder under -Path with:
      * Backup-GPO -All output (one {backup-id} folder per GPO + manifest.xml)
      * gpo-links.csv - every link (target, GPO, order, enabled, enforced) and
        blocked-inheritance flag, because GPO backups do NOT contain links
      * reports\<GPO>.html - Get-GPOReport per GPO for human review
    Backup sets older than -RetentionDays are removed (ShouldProcess-guarded).

.PARAMETER Path
    Root folder for backups (local path or UNC).

.PARAMETER RetentionDays
    Age in days after which old backup sets are deleted.

.PARAMETER DomainDN
    Domain distinguished name (used to enumerate OUs for link export).

.EXAMPLE
    .\Backup-LabGpo.ps1 -Path C:\GPOBackups -WhatIf

.NOTES
    Lab: win-lab-02-03-gpo-design-and-filtering. Validation status: static review.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateNotNullOrEmpty()]
    [string]$Path = 'C:\GPOBackups',

    [ValidateRange(1, 3650)]
    [int]$RetentionDays = 30,

    [ValidatePattern('^DC=[^,]+(,DC=[^,]+)+$')]
    [string]$DomainDN = 'DC=corp,DC=example,DC=com'
)

#Requires -Modules GroupPolicy, ActiveDirectory
$ErrorActionPreference = 'Stop'

$set = Join-Path $Path (Get-Date -Format 'yyyyMMdd-HHmmss')
$reports = Join-Path $set 'reports'

if ($PSCmdlet.ShouldProcess($set, 'Create backup set and run Backup-GPO -All')) {
    New-Item -Path $reports -ItemType Directory -Force | Out-Null
    $backups = Backup-GPO -All -Path $set -Comment "Lab backup $(Get-Date -Format s)"

    $targets = @($DomainDN) + (Get-ADOrganizationalUnit -Filter * | Select-Object -ExpandProperty DistinguishedName)
    $links = foreach ($t in $targets) {
        $inh = Get-GPInheritance -Target $t
        foreach ($l in $inh.GpoLinks) {
            [pscustomobject]@{
                Target = $t; Gpo = $l.DisplayName; Order = $l.Order; Enabled = $l.Enabled
                Enforced = $l.Enforced; TargetBlocksInheritance = $inh.GpoInheritanceBlocked
            }
        }
    }
    $links | Export-Csv -Path (Join-Path $set 'gpo-links.csv') -NoTypeInformation -Encoding UTF8

    foreach ($gpo in Get-GPO -All) {
        $safe = $gpo.DisplayName -replace '[\\/:*?"<>|]', '_'
        Get-GPOReport -Guid $gpo.Id -ReportType Html -Path (Join-Path $reports "$safe.html")
    }
    $backups | Select-Object DisplayName, Id, GpoId, BackupDirectory
}

Get-ChildItem -Path $Path -Directory -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -match '^\d{8}-\d{6}$' -and $_.CreationTime -lt (Get-Date).AddDays(-$RetentionDays) } |
    ForEach-Object {
        if ($PSCmdlet.ShouldProcess($_.FullName, 'Remove expired backup set')) {
            Remove-Item -Path $_.FullName -Recurse -Force
        }
    }
