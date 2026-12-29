<#
.SYNOPSIS
    Checks on CL01, in the user's session, which preference items of U-GPP-Basics were applied (PASS/FAIL table).

.DESCRIPTION
    Tasks 4-6 of lab win-lab-02-03-04-gpp-items-actions-and-common-options. Run as the test user (not elevated) after
    gpupdate /force. With -Tamper it first changes the delivered values the way a user would, so that the next
    refresh shows which actions restore them (Replace/Update) and which do not (Create, Apply once).

.PARAMETER Tamper
    Modify the delivered items before checking (run gpupdate /force afterwards and check again).

.EXAMPLE
    .\Test-LabGppResult.ps1 | Format-Table -AutoSize

.NOTES
    Lab: win-lab-02-03-04-gpp-items-actions-and-common-options. Validation status: static review - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [switch]$Tamper
)

$key = 'HKCU:\Software\Corp\GppLab'
$shortcut = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Corp Intranet.url'

if ($Tamper -and $PSCmdlet.ShouldProcess($key, 'Overwrite delivered values like a user would')) {
    foreach ($v in 'CreateValue', 'ReplaceValue', 'UpdateValue') { Set-ItemProperty -Path $key -Name $v -Value 'user-changed' }
    New-ItemProperty -Path $key -Name 'OldValue' -Value 'should-disappear' -PropertyType String -Force | Out-Null
    [Environment]::SetEnvironmentVariable('CORP_SITE', 'user-changed', 'User')
    Remove-Item $shortcut -ErrorAction SilentlyContinue
    Write-Output 'Tampered. Run gpupdate /target:user /force, then run this script again without -Tamper.'
    return
}

function Get-Reg($name) { (Get-ItemProperty -Path $key -Name $name -ErrorAction SilentlyContinue).$name }

$checks = @(
    @{ Item = 'Registry Create';  Expected = 'created or user-changed (Create never overwrites)'; Actual = Get-Reg 'CreateValue'; Pass = { $null -ne $args[0] } }
    @{ Item = 'Registry Replace'; Expected = 'replaced';  Actual = Get-Reg 'ReplaceValue'; Pass = { $args[0] -eq 'replaced' } }
    @{ Item = 'Registry Update';  Expected = 'updated';   Actual = Get-Reg 'UpdateValue';  Pass = { $args[0] -eq 'updated' } }
    @{ Item = 'Registry Delete';  Expected = '<absent>';  Actual = Get-Reg 'OldValue';     Pass = { $null -eq $args[0] } }
    @{ Item = 'Environment';      Expected = 'HQ';        Actual = [Environment]::GetEnvironmentVariable('CORP_SITE', 'User'); Pass = { $args[0] -eq 'HQ' } }
    @{ Item = 'Folder';           Expected = 'exists';    Actual = (Test-Path "$env:USERPROFILE\CorpData"); Pass = { $args[0] } }
    @{ Item = 'File (apply once)'; Expected = 'exists';   Actual = (Test-Path "$env:USERPROFILE\CorpData\Readme-Template.txt"); Pass = { $args[0] } }
    @{ Item = 'Shortcut';         Expected = 'exists';    Actual = (Test-Path $shortcut); Pass = { $args[0] } }
    @{ Item = 'Immediate task';   Expected = 'marker file'; Actual = (Test-Path "$env:LOCALAPPDATA\GppLab-task-ran.txt"); Pass = { $args[0] } }
)
foreach ($c in $checks) {
    [pscustomobject]@{ Item = $c.Item; Expected = $c.Expected; Actual = $c.Actual; Result = if (& $c.Pass $c.Actual) { 'PASS' } else { 'FAIL' } }
}
