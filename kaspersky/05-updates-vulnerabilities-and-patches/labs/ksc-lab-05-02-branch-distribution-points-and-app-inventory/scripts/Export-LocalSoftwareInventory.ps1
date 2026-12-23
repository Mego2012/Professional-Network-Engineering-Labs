<#
.SYNOPSIS
    Exports the installed-software list of a Windows device from the uninstall registry keys,
    to compare with the Kaspersky Security Center Applications registry for the same device.

.DESCRIPTION
    Read-only (writes only the CSV). Reads HKLM 64-bit and 32-bit uninstall keys and, optionally,
    the current user's key, skips system components and updates without a display name, and writes
    Name, Version, Publisher, InstallDate and Scope to a CSV. KSC builds its Applications registry
    from the same kind of data reported by Network Agent, so the two lists should match except for
    per-user installations and entries KSC filters out.

.PARAMETER Path
    Output CSV.

.PARAMETER IncludeCurrentUser
    Also read HKCU (per-user installs; KSC may not list them).

.EXAMPLE
    .\Export-LocalSoftwareInventory.ps1 -Path C:\Lab\inventory-$env:COMPUTERNAME.csv

.NOTES
    Lab: ksc-lab-05-02-branch-distribution-points-and-app-inventory. Validation status: static review.
#>
[CmdletBinding()]
param(
    [string]$Path = (Join-Path -Path $env:PUBLIC -ChildPath "inventory-$env:COMPUTERNAME.csv"),
    [switch]$IncludeCurrentUser
)

$ErrorActionPreference = 'Stop'

$sources = @(
    @{ Scope = 'Machine64'; Key = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*' }
    @{ Scope = 'Machine32'; Key = 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*' }
)
if ($IncludeCurrentUser) {
    $sources += @{ Scope = 'User'; Key = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*' }
}

$rows = foreach ($s in $sources) {
    Get-ItemProperty -Path $s.Key -ErrorAction SilentlyContinue |
        Where-Object {
            $_.PSObject.Properties['DisplayName'] -and $_.DisplayName -and
            -not ($_.PSObject.Properties['SystemComponent'] -and $_.SystemComponent -eq 1) -and
            -not ($_.PSObject.Properties['ParentKeyName'] -and $_.ParentKeyName)
        } |
        ForEach-Object {
            [pscustomobject]@{
                Name        = $_.DisplayName
                Version     = $_.DisplayVersion
                Publisher   = $_.Publisher
                InstallDate = $_.InstallDate
                Scope       = $s.Scope
            }
        }
}

$rows = $rows | Sort-Object -Property Name, Version -Unique
$rows | Export-Csv -LiteralPath $Path -NoTypeInformation -Encoding UTF8
Write-Output ('{0} applications written to {1}' -f @($rows).Count, $Path)
$rows | Group-Object -Property Publisher | Sort-Object -Property Count -Descending | Select-Object -First 5 Count, Name
