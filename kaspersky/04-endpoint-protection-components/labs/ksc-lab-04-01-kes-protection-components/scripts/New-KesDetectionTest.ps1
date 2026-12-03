<#
.SYNOPSIS
    Triggers harmless, industry-standard test detections to prove that KES File Threat
    Protection and AMSI Protection work and report to KSC.

.DESCRIPTION
    Two tests, each optional and guarded by -WhatIf / -Confirm:
      * EICAR  - writes the standard EICAR anti-malware test string (a harmless text file that
                 every anti-malware product detects by agreement) to a test folder, waits,
                 and checks whether File Threat Protection removed or blocked it.
      * AMSI   - evaluates Microsoft's documented AMSI test sample string as a PowerShell
                 script block. An AMSI provider (KES AMSI Protection) blocks it with
                 "This script contains malicious content and has been blocked".
    Both strings are assembled at run time from two halves so that this script file itself
    is not detected when stored in the repository.
    Use only on lab or authorized test devices; the detections create events in KSC.

.PARAMETER Test
    Which tests to run.

.PARAMETER TestFolder
    Folder for the EICAR file. Must not be excluded from scanning.

.PARAMETER WaitSeconds
    Time to give File Threat Protection to react.

.EXAMPLE
    .\New-KesDetectionTest.ps1 -WhatIf

.EXAMPLE
    .\New-KesDetectionTest.ps1 -Test Eicar, Amsi

.NOTES
    Lab: ksc-lab-04-01-kes-protection-components. Validation status: static review.
    EICAR: https://www.eicar.org  AMSI test sample: Microsoft AMSI documentation.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateSet('Eicar', 'Amsi')]
    [string[]]$Test = @('Eicar', 'Amsi'),
    [string]$TestFolder = (Join-Path -Path $env:PUBLIC -ChildPath 'KesLabTest'),
    [ValidateRange(1, 60)]
    [int]$WaitSeconds = 5
)

$ErrorActionPreference = 'Stop'
$results = [System.Collections.Generic.List[object]]::new()

if ('Eicar' -in $Test) {
    $eicar = 'X5O!P%@AP[4\PZX54(P^)7CC)7}$EICAR-' + 'STANDARD-ANTIVIRUS-TEST-FILE!$H+H*'
    $file = Join-Path -Path $TestFolder -ChildPath ('eicar-{0:yyyyMMddHHmmss}.com' -f (Get-Date))
    if ($PSCmdlet.ShouldProcess($file, 'Write EICAR test file')) {
        if (-not (Test-Path -LiteralPath $TestFolder)) { New-Item -Path $TestFolder -ItemType Directory | Out-Null }
        $detected = $false
        $detail = ''
        try {
            [System.IO.File]::WriteAllText($file, $eicar, [System.Text.Encoding]::ASCII)
            Start-Sleep -Seconds $WaitSeconds
            if (-not (Test-Path -LiteralPath $file)) {
                $detected = $true; $detail = 'File removed after write'
            }
            else {
                try {
                    $null = [System.IO.File]::ReadAllBytes($file)
                    $detail = 'File still readable - File Threat Protection did not act'
                }
                catch { $detected = $true; $detail = "Read blocked: $($_.Exception.Message)" }
            }
        }
        catch { $detected = $true; $detail = "Write blocked: $($_.Exception.Message)" }
        $results.Add([pscustomobject]@{ Test = 'EICAR'; Detected = $detected; Detail = $detail })
        if (-not $detected) { Remove-Item -LiteralPath $file -ErrorAction SilentlyContinue }
    }
}

if ('Amsi' -in $Test) {
    $sample = 'AMSI Test Sample: ' + '7e72c3ce-861b-4339-8740-0ac1484f1386'
    if ($PSCmdlet.ShouldProcess('PowerShell script block', 'Evaluate AMSI test sample')) {
        $detected = $false
        $detail = ''
        try {
            $null = [scriptblock]::Create("'$sample'").Invoke()
            $detail = 'Script block ran - no AMSI provider blocked it'
        }
        catch {
            $msg = $_.Exception.Message
            $detected = $msg -match 'malicious content|antivirus'
            $detail = $msg
        }
        $results.Add([pscustomobject]@{ Test = 'AMSI'; Detected = $detected; Detail = $detail })
    }
}

$results | Format-Table -AutoSize -Wrap | Out-String -Width 200 | Write-Output
if ($results | Where-Object { -not $_.Detected }) {
    Write-Warning 'At least one test was not detected. Check the KES policy (component on, no exclusion for the test folder).'
}
