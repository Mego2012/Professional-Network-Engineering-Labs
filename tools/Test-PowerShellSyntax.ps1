<#
.SYNOPSIS
    Parse every PowerShell script in the repository and run PSScriptAnalyzer.

.DESCRIPTION
    Uses the PowerShell language parser (System.Management.Automation.Language.Parser)
    to detect syntax errors without executing any script. If the PSScriptAnalyzer
    module is available, Error-severity rules are also enforced.

.EXAMPLE
    pwsh -NoProfile -File tools/Test-PowerShellSyntax.ps1 windows-server
#>
[CmdletBinding()]
param(
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$Path = @('.')
)

$ErrorActionPreference = 'Stop'
$files = foreach ($p in $Path) {
    Get-ChildItem -Path $p -Recurse -File -Include *.ps1, *.psm1, *.psd1 |
        Where-Object { $_.FullName -notmatch '[\\/]\.git[\\/]' }
}

$failures = 0
foreach ($file in $files) {
    $tokens = $null
    $parseErrors = $null
    [System.Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$tokens, [ref]$parseErrors) | Out-Null
    if ($parseErrors.Count -gt 0) {
        $failures++
        foreach ($e in $parseErrors) {
            Write-Output ("ERROR {0}:{1}: {2}" -f $file.FullName, $e.Extent.StartLineNumber, $e.Message)
        }
    }
}

$analyzer = Get-Module -ListAvailable -Name PSScriptAnalyzer
if ($analyzer -and $files) {
    $results = $files | ForEach-Object { Invoke-ScriptAnalyzer -Path $_.FullName -Severity Error }
    foreach ($r in $results) {
        $failures++
        Write-Output ("ERROR {0}:{1}: [{2}] {3}" -f $r.ScriptPath, $r.Line, $r.RuleName, $r.Message)
    }
    $warnings = $files | ForEach-Object { Invoke-ScriptAnalyzer -Path $_.FullName -Severity Warning }
    foreach ($w in $warnings) {
        Write-Output ("WARN  {0}:{1}: [{2}] {3}" -f $w.ScriptPath, $w.Line, $w.RuleName, $w.Message)
    }
} else {
    Write-Output 'PSScriptAnalyzer not installed: parser-only check.'
}

Write-Output ("[powershell] {0}: {1} files checked, {2} error(s)" -f $(if ($failures) { 'FAILED' } else { 'OK' }), @($files).Count, $failures)
if ($failures) { exit 1 }
