<#
.SYNOPSIS
    Writes a known amount of incompressible change data inside a lab VM (default C:\LabChange).

.DESCRIPTION
    Used between backup job runs in labs 02-02 and 03-03 so that each incremental restore point has a
    predictable size. Each file is 64 MB of cryptographically random bytes, which neither compression nor
    deduplication can shrink. Optionally removes the previous run's files so the VM disk does not grow forever
    (deleted blocks are still changed blocks for the next incremental).

.PARAMETER SizeMB
    Amount of new data to write, in MB (rounded up to a multiple of 64).

.PARAMETER Path
    Target folder (default C:\LabChange).

.PARAMETER ReplacePrevious
    Delete files written by earlier runs before writing new ones.

.EXAMPLE
    .\New-LabChangeData.ps1 -SizeMB 1024 -WhatIf
    .\New-LabChangeData.ps1 -SizeMB 1024

.NOTES
    Lab: vbr-lab-02-02-backup-chains-and-3-2-1-1-0-baseline. Validation status: static review (not executed).
    No Veeam cmdlets; runs inside the protected VM.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateRange(64, 20480)]
    [int]$SizeMB = 1024,
    [string]$Path = 'C:\LabChange',
    [switch]$ReplacePrevious
)

$ErrorActionPreference = 'Stop'
$chunk = 64MB
$count = [math]::Ceiling($SizeMB / 64)

if (-not (Test-Path $Path) -and $PSCmdlet.ShouldProcess($Path, 'Create folder')) {
    New-Item -ItemType Directory -Path $Path | Out-Null
}
if ($ReplacePrevious -and (Test-Path $Path) -and $PSCmdlet.ShouldProcess($Path, 'Delete previous change files')) {
    Get-ChildItem -Path $Path -Filter 'change-*.bin' | Remove-Item -Force
}

$rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
$buffer = New-Object byte[] $chunk
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
try {
    for ($i = 1; $i -le $count; $i++) {
        $file = Join-Path $Path ("change-{0}-{1:D3}.bin" -f $stamp, $i)
        if ($PSCmdlet.ShouldProcess($file, 'Write 64 MB random data')) {
            $rng.GetBytes($buffer)
            [System.IO.File]::WriteAllBytes($file, $buffer)
        }
    }
}
finally {
    $rng.Dispose()
}
[pscustomobject]@{ Path = $Path; FilesWritten = $count; SizeMB = $count * 64; Time = Get-Date }
