<#
.SYNOPSIS
    Creates Install From Media (IFM) on a healthy DC and copies it to the server being promoted.

.DESCRIPTION
    Implements Task 5 of lab win-lab-02-01-03-dc-failure-metadata-cleanup. Runs on DC01:
      ntdsutil "activate instance ntds" "ifm" "create sysvol full <Path>" quit quit
    then optionally copies the media to the target server's C:\IFM over a PSSession. IFM contains the AD
    database and SYSVOL including password hashes: protect it like a DC backup and delete it after use.
    Media older than the tombstone lifetime (180 days by default) must not be used.

.PARAMETER Path
    Local folder for the media. Must be empty or absent. Default C:\IFM

.PARAMETER CopyToComputer
    Optional target server (e.g. DC02) to receive the media in C:\IFM.

.PARAMETER Credential
    Credential for the copy (the target is not yet a domain member after a rebuild: use its local Administrator).

.EXAMPLE
    .\New-LabIfmMedia.ps1 -CopyToComputer 10.0.100.11 -Credential (Get-Credential DC02\Administrator) -WhatIf

.NOTES
    Lab: win-lab-02-01-03-dc-failure-metadata-cleanup. Validation status: static review - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateNotNullOrEmpty()]
    [string]$Path = 'C:\IFM',

    [string]$CopyToComputer,

    [System.Management.Automation.PSCredential]
    [System.Management.Automation.Credential()]
    $Credential = [System.Management.Automation.PSCredential]::Empty
)

$ErrorActionPreference = 'Stop'

if ((Test-Path -Path $Path) -and (Get-ChildItem -Path $Path -Force | Select-Object -First 1)) {
    throw "$Path is not empty. Remove old media first - stale IFM is a security and tombstone risk."
}

if ($PSCmdlet.ShouldProcess($Path, 'ntdsutil ifm create sysvol full')) {
    & ntdsutil.exe 'activate instance ntds' 'ifm' "create sysvol full $Path" quit quit
    if ($LASTEXITCODE -ne 0) { throw "ntdsutil failed with exit code $LASTEXITCODE" }
    Get-ChildItem -Path $Path -Recurse -File | Measure-Object -Property Length -Sum |
        Select-Object @{ n = 'Files'; e = { $_.Count } }, @{ n = 'SizeMB'; e = { [math]::Round($_.Sum / 1MB, 1) } }
}

if ($CopyToComputer -and $PSCmdlet.ShouldProcess($CopyToComputer, "Copy $Path to C:\IFM")) {
    $p = @{ ComputerName = $CopyToComputer }
    if ($Credential -ne [System.Management.Automation.PSCredential]::Empty) { $p.Credential = $Credential }
    $s = New-PSSession @p
    try { Copy-Item -Path $Path -Destination 'C:\IFM' -ToSession $s -Recurse -Force }
    finally { Remove-PSSession $s }
}
