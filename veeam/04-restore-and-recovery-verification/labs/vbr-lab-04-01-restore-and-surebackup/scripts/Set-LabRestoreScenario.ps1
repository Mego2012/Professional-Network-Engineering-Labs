<#
.SYNOPSIS
    Seeds verifiable test data before backup and checks it after restore.

.DESCRIPTION
    Used in lab vbr-lab-04-01-restore-and-surebackup.
      -Mode SeedFiles   (run on FS01): creates D:\Shares\Finance (or C:\ if no D:) with test files and
                        writes a SHA-256 manifest next to them.
      -Mode VerifyFiles (run on FS01 after a restore): recomputes hashes and compares them with the manifest.
      -Mode SeedAD      (run on a DC): creates OU=RestoreLab with user 'rl.auditor' in group 'GG-RestoreLab'.
      -Mode DeleteAD    (run on a DC): deletes the user (the "incident" for Veeam Explorer for AD).
      -Mode VerifyAD    (run on a DC): checks that the user exists again and is in the group.
    No passwords are set by this script: the test user is created disabled without a password;
    the AD restore exercise is about the object, its attributes and group membership.

.PARAMETER Mode
    SeedFiles, VerifyFiles, SeedAD, DeleteAD or VerifyAD.

.PARAMETER Path
    Folder for the test files (default D:\Shares\Finance, falls back to C:\Shares\Finance).

.EXAMPLE
    .\Set-LabRestoreScenario.ps1 -Mode SeedFiles -WhatIf

.EXAMPLE
    .\Set-LabRestoreScenario.ps1 -Mode DeleteAD -Confirm

.NOTES
    Lab: vbr-lab-04-01-restore-and-surebackup. Validation status: static review.
    Veeam PowerShell reference: https://helpcenter.veeam.com/docs/vbr/powershell/
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
param(
    [Parameter(Mandatory)]
    [ValidateSet('SeedFiles', 'VerifyFiles', 'SeedAD', 'DeleteAD', 'VerifyAD')]
    [string]$Mode,

    [string]$Path
)

$ErrorActionPreference = 'Stop'
if (-not $Path) {
    $Path = if (Test-Path 'D:\') { 'D:\Shares\Finance' } else { 'C:\Shares\Finance' }
}
$manifest = Join-Path $Path 'manifest.sha256.csv'
$domainDn = 'DC=corp,DC=example,DC=com'
$ouDn = "OU=RestoreLab,$domainDn"

switch ($Mode) {
    'SeedFiles' {
        if ($PSCmdlet.ShouldProcess($Path, 'Create 20 test files and a SHA-256 manifest')) {
            New-Item -Path $Path -ItemType Directory -Force | Out-Null
            1..20 | ForEach-Object {
                $file = Join-Path $Path ('invoice-{0:d4}.txt' -f $_)
                $lines = 1..200 | ForEach-Object { "Line $_ generated $(Get-Date -Format o) $([guid]::NewGuid())" }
                Set-Content -Path $file -Value $lines -Encoding utf8
            }
            Get-ChildItem -Path $Path -Filter 'invoice-*.txt' | Get-FileHash -Algorithm SHA256 |
                Select-Object @{ n = 'Name'; e = { Split-Path $_.Path -Leaf } }, Hash |
                Export-Csv -Path $manifest -NoTypeInformation
        }
    }
    'VerifyFiles' {
        $expected = Import-Csv -Path $manifest
        foreach ($e in $expected) {
            $f = Join-Path $Path $e.Name
            $actual = if (Test-Path $f) { (Get-FileHash -Path $f -Algorithm SHA256).Hash } else { $null }
            [pscustomobject]@{ File = $e.Name; Present = [bool]$actual; HashMatch = ($actual -eq $e.Hash) }
        }
    }
    'SeedAD' {
        Import-Module ActiveDirectory
        if (-not (Get-ADOrganizationalUnit -Filter "DistinguishedName -eq '$ouDn'")) {
            if ($PSCmdlet.ShouldProcess($ouDn, 'Create OU (protection from accidental deletion off for the lab)')) {
                New-ADOrganizationalUnit -Name 'RestoreLab' -Path $domainDn -ProtectedFromAccidentalDeletion $false
            }
        }
        if ($PSCmdlet.ShouldProcess('rl.auditor', 'Create disabled test user and group')) {
            New-ADGroup -Name 'GG-RestoreLab' -GroupScope Global -Path $ouDn -ErrorAction SilentlyContinue
            New-ADUser -Name 'RestoreLab Auditor' -SamAccountName 'rl.auditor' -Path $ouDn `
                -Title 'External auditor' -Department 'Finance' -Enabled $false
            Add-ADGroupMember -Identity 'GG-RestoreLab' -Members 'rl.auditor'
        }
    }
    'DeleteAD' {
        Import-Module ActiveDirectory
        if ($PSCmdlet.ShouldProcess('rl.auditor', 'Delete user (simulated incident)')) {
            Remove-ADUser -Identity 'rl.auditor' -Confirm:$false
        }
    }
    'VerifyAD' {
        Import-Module ActiveDirectory
        $u = Get-ADUser -Filter "SamAccountName -eq 'rl.auditor'" -Properties Title, Department, MemberOf
        [pscustomobject]@{
            UserPresent = [bool]$u
            Title       = $u.Title
            Department  = $u.Department
            InGroup     = [bool]($u.MemberOf -match 'CN=GG-RestoreLab,')
        }
    }
}
