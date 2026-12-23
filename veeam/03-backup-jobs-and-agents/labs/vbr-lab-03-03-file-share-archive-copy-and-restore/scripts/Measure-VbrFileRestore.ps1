<#
.SYNOPSIS
    Verifies a restored copy of a file share against its SHA-256 manifest and computes restore throughput and RTO.

.DESCRIPTION
    Runs on VBR01 or SRV-FS02 after an "entire share" or "files and folders" restore (labs 03-03 and 03-04).
    Reads the manifest written by New-LabShareData.ps1 (lab 03-02), hashes every file below -RestoredPath,
    and reports matching, changed and missing files. With -Start and -End (copy them from the restore session
    in the console) it computes the restore duration, MB/s and whether the RTO target was met. Read-only.

.PARAMETER RestoredPath
    UNC or local path of the restored share, e.g. \\srv-fs02.corp.example.com\ProjectsRestore.

.PARAMETER ManifestPath
    CSV manifest (RelativePath, Length, Sha256). Copy it from SRV-FS02 C:\LabManifest if you run this on VBR01.

.EXAMPLE
    .\Measure-VbrFileRestore.ps1 -RestoredPath \\srv-fs02.corp.example.com\ProjectsRestore -ManifestPath .\projects-manifest.csv `
        -Start '2026-12-21 10:02:11' -End '2026-12-21 10:05:40' -RtoMinutes 15

.NOTES
    Labs: vbr-lab-03-03-file-share-archive-copy-and-restore, vbr-lab-03-04-agent-and-file-share-recovery-drill.
    Validation status: static review (not executed). No Veeam cmdlets.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$RestoredPath,
    [Parameter(Mandatory)]
    [string]$ManifestPath,
    [datetime]$Start,
    [datetime]$End,
    [ValidateRange(1, 1440)]
    [int]$RtoMinutes = 15
)

$ErrorActionPreference = 'Stop'

$manifest = Import-Csv -Path $ManifestPath
$ok = 0; $changed = 0; $missing = 0; [long]$bytes = 0
foreach ($entry in $manifest) {
    $full = Join-Path $RestoredPath $entry.RelativePath
    if (-not (Test-Path -LiteralPath $full)) { $missing++; continue }
    $bytes += (Get-Item -LiteralPath $full).Length
    if ((Get-FileHash -LiteralPath $full -Algorithm SHA256).Hash -eq $entry.Sha256) { $ok++ } else { $changed++ }
}

$result = [ordered]@{
    RestoredPath = $RestoredPath
    InManifest   = $manifest.Count
    Ok           = $ok
    Changed      = $changed
    Missing      = $missing
    RestoredGB   = [math]::Round($bytes / 1GB, 2)
}
if ($PSBoundParameters.ContainsKey('Start') -and $PSBoundParameters.ContainsKey('End')) {
    $seconds = ($End - $Start).TotalSeconds
    $result.DurationMin = [math]::Round($seconds / 60, 1)
    $result.MBps = if ($seconds -gt 0) { [math]::Round(($bytes / 1MB) / $seconds, 1) } else { $null }
    $result.RtoMet = ($seconds / 60) -le $RtoMinutes
}
[pscustomobject]$result
