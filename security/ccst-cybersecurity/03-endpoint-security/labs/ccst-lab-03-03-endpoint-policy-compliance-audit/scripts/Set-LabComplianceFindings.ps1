<#
.SYNOPSIS
    Seed CL02 with typical compliance findings for lab 03-03 (lab VM only).
.DESCRIPTION
    Creates deliberate, reversible findings so the audit has something to find:
      - disables the Public firewall profile                       (EP-02)
      - adds local user 'temp.support' to Administrators            (EP-03)
      - adds a Defender path exclusion C:\Temp\Tools                (EP-01)
      - registers a fake unapproved program 'LabRemoteAssist 2.1'   (EP-06, registry entry only, nothing installed)
      - creates an old backup folder dated 10 days ago               (EP-07)
    Run -Undo to remove everything. Supports -WhatIf.
.EXAMPLE
    .\Set-LabComplianceFindings.ps1 -BackupRoot E:\Backups
    .\Set-LabComplianceFindings.ps1 -Undo
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$BackupRoot = 'E:\Backups',
    [switch]$Undo
)

$fakeKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\LabRemoteAssist'

if ($Undo) {
    if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Remove seeded findings')) {
        Set-NetFirewallProfile -Profile Public -Enabled True
        Remove-LocalGroupMember -Group Administrators -Member 'temp.support' -ErrorAction SilentlyContinue
        Remove-LocalUser -Name 'temp.support' -ErrorAction SilentlyContinue
        Remove-MpPreference -ExclusionPath 'C:\Temp\Tools' -ErrorAction SilentlyContinue
        Remove-Item -Path $fakeKey -Recurse -ErrorAction SilentlyContinue
        'Seeded findings removed.'
    }
    return
}

if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Seed compliance findings')) {
    Set-NetFirewallProfile -Profile Public -Enabled False
    if (-not (Get-LocalUser -Name 'temp.support' -ErrorAction SilentlyContinue)) {
        New-LocalUser -Name 'temp.support' -NoPassword -Description 'Lab 03-03 seeded finding' | Out-Null
    }
    Add-LocalGroupMember -Group Administrators -Member 'temp.support' -ErrorAction SilentlyContinue
    Add-MpPreference -ExclusionPath 'C:\Temp\Tools'
    New-Item -Path $fakeKey -Force | Out-Null
    New-ItemProperty -Path $fakeKey -Name DisplayName -Value 'LabRemoteAssist' -Force | Out-Null
    New-ItemProperty -Path $fakeKey -Name DisplayVersion -Value '2.1' -Force | Out-Null
    New-ItemProperty -Path $fakeKey -Name Publisher -Value 'Unknown (lab finding)' -Force | Out-Null
    $old = Join-Path -Path $BackupRoot -ChildPath ('LabData-{0:yyyyMMdd}-0200' -f (Get-Date).AddDays(-10))
    New-Item -Path $old -ItemType Directory -Force | Out-Null
    (Get-Item -LiteralPath $old).LastWriteTime = (Get-Date).AddDays(-10)
    'Findings seeded on ' + $env:COMPUTERNAME
}
