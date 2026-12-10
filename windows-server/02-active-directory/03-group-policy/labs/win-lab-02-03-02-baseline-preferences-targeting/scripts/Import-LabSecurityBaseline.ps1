<#
.SYNOPSIS
    Imports Microsoft Security Compliance Toolkit baseline GPO backups into the domain and links them.

.DESCRIPTION
    Implements Task 2 of lab win-lab-02-03-02-baseline-preferences-targeting. The toolkit ZIP for each product
    contains a GPOs folder with GPO backups (one subfolder per backup GUID). This script:
      1. Lists the backups in -BaselinePath (Get-ChildItem + bkupInfo.xml display names)
      2. Imports the selected backups with Import-GPO -CreateIfNeeded into GPOs named '<Prefix><backup name>'
      3. Links each to its target OU (map passed in -LinkMap) as the LAST link (lowest priority), so the
         CORP-*-Exceptions GPO linked above it can override documented deviations
    Nothing is linked to the domain root. Every change honours -WhatIf.

.PARAMETER BaselinePath
    The extracted toolkit 'GPOs' folder.

.PARAMETER LinkMap
    Hashtable: backup display-name pattern => OU DN. Example:
    @{ '*Member Server*' = 'OU=Servers,OU=Corp,DC=corp,DC=example,DC=com'; '*Windows 11*Computer*' = 'OU=Workstations,OU=Computers,OU=Corp,DC=corp,DC=example,DC=com' }

.PARAMETER Prefix
    Name prefix for imported GPOs. Default 'MSFT-'.

.PARAMETER ListOnly
    Only list the backups found.

.EXAMPLE
    .\Import-LabSecurityBaseline.ps1 -BaselinePath C:\Baselines\WS2025\GPOs -ListOnly

.NOTES
    Lab: win-lab-02-03-02-baseline-preferences-targeting. Validation status: static review - not executed.
    Backup names differ between baseline releases: always run -ListOnly first and adapt -LinkMap.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateScript({ Test-Path -Path $_ -PathType Container })]
    [string]$BaselinePath,

    [hashtable]$LinkMap = @{},

    [ValidateNotNullOrEmpty()]
    [string]$Prefix = 'MSFT-',

    [switch]$ListOnly
)

$ErrorActionPreference = 'Stop'
Import-Module GroupPolicy

$backups = foreach ($dir in Get-ChildItem -Path $BaselinePath -Directory) {
    $info = Join-Path -Path $dir.FullName -ChildPath 'bkupInfo.xml'
    if (Test-Path -Path $info) {
        $x = [xml](Get-Content -Path $info -Raw)
        [pscustomobject]@{ BackupId = $dir.Name.Trim('{}'); DisplayName = $x.BackupInst.GPODisplayName.'#cdata-section' }
    }
}
if ($ListOnly -or -not $LinkMap.Count) {
    $backups | Sort-Object DisplayName
    if (-not $LinkMap.Count) { Write-Warning 'No -LinkMap given: nothing imported. Choose backups from the list above.' }
    return
}

foreach ($pattern in $LinkMap.Keys) {
    foreach ($b in $backups | Where-Object DisplayName -Like $pattern) {
        $target = "$Prefix$($b.DisplayName)"
        if ($target.Length -gt 255) { $target = $target.Substring(0, 255) }
        if ($PSCmdlet.ShouldProcess($target, "Import-GPO backup $($b.BackupId)")) {
            $null = Import-GPO -BackupId $b.BackupId -Path $BaselinePath -TargetName $target -CreateIfNeeded
        }
        $ou = $LinkMap[$pattern]
        $linked = (Get-GPInheritance -Target $ou).GpoLinks | Where-Object DisplayName -EQ $target
        if (-not $linked -and $PSCmdlet.ShouldProcess($ou, "Link $target (lowest priority)")) {
            $count = @((Get-GPInheritance -Target $ou).GpoLinks).Count
            $null = New-GPLink -Name $target -Target $ou -LinkEnabled Yes -Order ($count + 1)
        }
    }
}
Get-GPO -All | Where-Object DisplayName -Like "$Prefix*" | Select-Object DisplayName, GpoStatus, ModificationTime
