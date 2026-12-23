<#
.SYNOPSIS
    Copy a folder to a backup location and prove the copy with SHA-256 hashes (lab 03-01).
.DESCRIPTION
    Uses robocopy to mirror -Source to a dated folder under -Destination, then hashes every
    file on both sides and reports any file that is missing or different. A backup is only
    trusted after this comparison (or a restore test) succeeds.
.EXAMPLE
    .\Backup-LabData.ps1 -Source C:\LabData -Destination E:\Backups -WhatIf
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][string]$Source,
    [Parameter(Mandatory)][string]$Destination
)

$target = Join-Path -Path $Destination -ChildPath ('LabData-{0:yyyyMMdd-HHmm}' -f (Get-Date))
if ($PSCmdlet.ShouldProcess($target, "Copy $Source")) {
    robocopy $Source $target /E /COPY:DAT /R:1 /W:1 /NP /LOG:"$target.log" | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "robocopy failed with exit code $LASTEXITCODE (see $target.log)" }

    $srcHashes = Get-ChildItem -LiteralPath $Source -Recurse -File | ForEach-Object {
        [pscustomobject]@{ Rel = $_.FullName.Substring($Source.Length); Hash = (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash }
    }
    $dstHashes = Get-ChildItem -LiteralPath $target -Recurse -File | ForEach-Object {
        [pscustomobject]@{ Rel = $_.FullName.Substring($target.Length); Hash = (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash }
    }
    $diff = Compare-Object -ReferenceObject $srcHashes -DifferenceObject $dstHashes -Property Rel, Hash
    $srcHashes | Export-Csv -Path "$target.sha256.csv" -NoTypeInformation
    if ($diff) {
        Write-Warning 'Backup verification FAILED:'
        $diff
    } else {
        "Backup verified: $(@($srcHashes).Count) files, all SHA-256 hashes match. Manifest: $target.sha256.csv"
    }
}
