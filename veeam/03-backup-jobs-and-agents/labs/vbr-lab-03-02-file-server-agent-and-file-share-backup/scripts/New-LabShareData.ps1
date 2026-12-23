<#
.SYNOPSIS
    Seeds, changes and verifies test data in a lab file share using a SHA-256 manifest.

.DESCRIPTION
    Used in labs 03-02, 03-03 and 03-04 on the file server SRV-FS02.
      -Action Seed     creates -Folders x -FilesPerFolder small text/binary files under -Root and writes
                       a manifest (relative path, size, SHA-256) to -ManifestPath.
      -Action Change   modifies -Count random files (new content) and records them in a change log, so you can
                       measure what an incremental file backup transfers.
      -Action Manifest rewrites the manifest from the current files (new baseline, for example right after
                       a backup run that you will restore to later).
      -Action Encrypt  SIMULATES ransomware for lab 03-04: renames -Count files to *.locked and overwrites them
                       with random bytes, and drops a ransom-note text file. Only works below -Root and asks
                       for confirmation (-WhatIf supported). Never run it outside the lab.
      -Action Verify   compares the current files with the manifest and reports missing/changed/ok counts.

.EXAMPLE
    .\New-LabShareData.ps1 -Action Seed -WhatIf
    .\New-LabShareData.ps1 -Action Seed
    .\New-LabShareData.ps1 -Action Change -Count 25
    .\New-LabShareData.ps1 -Action Verify

.NOTES
    Labs: vbr-lab-03-02 / 03-03 / 03-04. Validation status: static review (not executed).
    No Veeam cmdlets. The manifest is stored outside the share so that a "ransomware" run cannot alter it.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
param(
    [Parameter(Mandatory)]
    [ValidateSet('Seed', 'Change', 'Manifest', 'Encrypt', 'Verify')]
    [string]$Action,
    [string]$Root = 'D:\Shares\Projects',
    [string]$ManifestPath = 'C:\LabManifest\projects-manifest.csv',
    [ValidateRange(1, 200)]
    [int]$Folders = 20,
    [ValidateRange(1, 1000)]
    [int]$FilesPerFolder = 100,
    [ValidateRange(1, 100000)]
    [int]$Count = 25
)

$ErrorActionPreference = 'Stop'
$rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()

function Get-RandomBytes {
    param([int]$Length)
    $b = New-Object byte[] $Length
    $rng.GetBytes($b)
    $b
}

function Write-Manifest {
    $dir = Split-Path $ManifestPath -Parent
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
    Get-ChildItem -Path $Root -Recurse -File | ForEach-Object {
        [pscustomobject]@{
            RelativePath = $_.FullName.Substring($Root.Length).TrimStart('\')
            Length       = $_.Length
            Sha256       = (Get-FileHash -Path $_.FullName -Algorithm SHA256).Hash
        }
    } | Export-Csv -Path $ManifestPath -NoTypeInformation -Encoding UTF8
}

try {
    switch ($Action) {
        'Seed' {
            if ($PSCmdlet.ShouldProcess($Root, "Create $($Folders * $FilesPerFolder) files")) {
                for ($f = 1; $f -le $Folders; $f++) {
                    $dir = Join-Path $Root ("Project{0:D3}" -f $f)
                    New-Item -ItemType Directory -Path $dir -Force | Out-Null
                    for ($i = 1; $i -le $FilesPerFolder; $i++) {
                        $size = Get-Random -Minimum 4096 -Maximum 262144
                        [System.IO.File]::WriteAllBytes((Join-Path $dir ("doc{0:D4}.dat" -f $i)), (Get-RandomBytes $size))
                    }
                }
                Write-Manifest
                Write-Output "Seeded $($Folders * $FilesPerFolder) files under $Root; manifest $ManifestPath"
            }
        }
        'Change' {
            $files = Get-ChildItem -Path $Root -Recurse -File -Filter *.dat | Get-Random -Count $Count
            $log = Join-Path (Split-Path $ManifestPath -Parent) ("changes-{0:yyyyMMdd-HHmmss}.txt" -f (Get-Date))
            foreach ($file in $files) {
                if ($PSCmdlet.ShouldProcess($file.FullName, 'Overwrite with new content')) {
                    [System.IO.File]::WriteAllBytes($file.FullName, (Get-RandomBytes ([int]$file.Length)))
                    Add-Content -Path $log -Value $file.FullName
                }
            }
            Write-Output "Changed $(@($files).Count) files; list in $log (re-run -Action Seed later only if you want a new baseline)"
        }
        'Manifest' {
            if ($PSCmdlet.ShouldProcess($ManifestPath, 'Rewrite manifest from current files')) {
                Write-Manifest
                Write-Output "Manifest rewritten: $ManifestPath"
            }
        }
        'Encrypt' {
            if (-not (Test-Path $Root)) { throw "$Root not found" }
            $files = Get-ChildItem -Path $Root -Recurse -File -Filter *.dat | Get-Random -Count $Count
            if ($PSCmdlet.ShouldProcess($Root, "SIMULATED RANSOMWARE: overwrite and rename $(@($files).Count) files")) {
                foreach ($file in $files) {
                    [System.IO.File]::WriteAllBytes($file.FullName, (Get-RandomBytes ([int]$file.Length)))
                    Rename-Item -Path $file.FullName -NewName ($file.Name + '.locked')
                }
                Set-Content -Path (Join-Path $Root 'README-RESTORE-FILES.txt') -Value 'LAB SIMULATION - files were encrypted by the lab 03-04 exercise.'
                Write-Output ("Simulated encryption of {0} files at {1:yyyy-MM-dd HH:mm:ss}" -f @($files).Count, (Get-Date))
            }
        }
        'Verify' {
            $manifest = Import-Csv -Path $ManifestPath
            $ok = 0; $changed = 0; $missing = 0
            foreach ($entry in $manifest) {
                $full = Join-Path $Root $entry.RelativePath
                if (-not (Test-Path $full)) { $missing++; continue }
                if ((Get-FileHash -Path $full -Algorithm SHA256).Hash -eq $entry.Sha256) { $ok++ } else { $changed++ }
            }
            $extra = @(Get-ChildItem -Path $Root -Recurse -File | Where-Object { $_.Extension -eq '.locked' -or $_.Name -like 'README-RESTORE*' }).Count
            [pscustomobject]@{ Root = $Root; InManifest = $manifest.Count; Ok = $ok; Changed = $changed; Missing = $missing; RansomArtifacts = $extra }
        }
    }
}
finally {
    $rng.Dispose()
}
