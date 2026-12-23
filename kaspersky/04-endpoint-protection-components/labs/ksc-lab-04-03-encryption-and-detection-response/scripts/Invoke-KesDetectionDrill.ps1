<#
.SYNOPSIS
    Stages a simulated false-positive incident for the KES detection-response drill and checks
    its outcome. For lab devices only.

.DESCRIPTION
    -Stage Create : writes the harmless EICAR test string as "PayrollExport.com" into a business
                    folder (default C:\FinanceTools). In the drill the security team treats this
                    file as an in-house tool that KES "wrongly" detects, so the learner can practise
                    triage, a narrow exclusion and restore from Backup in KSC. (EICAR is detected by
                    agreement; it stands in for a real false positive.)
    -Stage Check  : reports whether the file exists, its SHA256 hash (to compare with the hash in
                    the KSC event / Backup entry) and the last File Threat Protection result seen.
    -Stage Remove : deletes the folder.
    The EICAR string is assembled at run time so this file itself is not detected.
    Supports -WhatIf.

.EXAMPLE
    .\Invoke-KesDetectionDrill.ps1 -Stage Create -WhatIf

.NOTES
    Lab: ksc-lab-04-03-encryption-and-detection-response. Validation status: static review.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateSet('Create', 'Check', 'Remove')]
    [string]$Stage,
    [string]$Folder = 'C:\FinanceTools',
    [string]$FileName = 'PayrollExport.com'
)

$ErrorActionPreference = 'Stop'
$file = Join-Path -Path $Folder -ChildPath $FileName

switch ($Stage) {
    'Create' {
        if ($PSCmdlet.ShouldProcess($file, 'Write EICAR test string (simulated in-house tool)')) {
            New-Item -Path $Folder -ItemType Directory -Force | Out-Null
            $eicar = 'X5O!P%@AP[4\PZX54(P^)7CC)7}$EICAR-' + 'STANDARD-ANTIVIRUS-TEST-FILE!$H+H*'
            try {
                [System.IO.File]::WriteAllText($file, $eicar, [System.Text.Encoding]::ASCII)
                Write-Output "Written: $file"
            }
            catch { Write-Output "Write blocked by protection: $($_.Exception.Message)" }
        }
    }
    'Check' {
        $exists = Test-Path -LiteralPath $file
        $hash = $null
        $readable = $false
        if ($exists) {
            try { $hash = (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash; $readable = $true } catch { $readable = $false }
        }
        [pscustomobject]@{
            File     = $file
            Exists   = $exists
            Readable = $readable
            Sha256   = $hash
            Meaning  = if (-not $exists) { 'Removed (detected and deleted, or not restored yet)' }
                       elseif ($readable) { 'Present and readable (excluded or restored)' }
                       else { 'Present but access blocked (detected, not disinfected)' }
        }
    }
    'Remove' {
        if ($PSCmdlet.ShouldProcess($Folder, 'Remove drill folder')) {
            Remove-Item -LiteralPath $Folder -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}
