<#
.SYNOPSIS
    Plants a harmless "legacy" Groups.xml with a cpassword attribute in a test GPO, so the SYSVOL audit has something to find.

.DESCRIPTION
    Lab win-lab-02-03-05-gpp-troubleshooting-and-cpassword-audit, Task 6. Since MS14-025 (2014) the GPMC no longer lets
    administrators type passwords into preference items, but old GPOs can still contain them. This script creates an
    UNLINKED GPO 'LEGACY-LocalAdminPassword' and writes Machine\Preferences\Groups\Groups.xml containing a local-user item
    whose cpassword value is the literal placeholder CHANGE_ME_LAB_ONLY (not a real encrypted password).
    The GPO is never linked, so no client processes it. -Remove deletes the GPO.

.PARAMETER Remove
    Delete the test GPO.

.EXAMPLE
    .\New-LabGppLegacyArtifact.ps1 -WhatIf

.NOTES
    Lab: win-lab-02-03-05-gpp-troubleshooting-and-cpassword-audit. Validation status: static review - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [switch]$Remove
)

$ErrorActionPreference = 'Stop'
Import-Module GroupPolicy
$name = 'LEGACY-LocalAdminPassword'
$domain = (Get-ADDomain).DNSRoot

if ($Remove) {
    if ($PSCmdlet.ShouldProcess($name, 'Remove test GPO')) { Remove-GPO -Name $name -ErrorAction SilentlyContinue }
    return
}

if ($PSCmdlet.ShouldProcess($name, 'Create unlinked GPO with a placeholder cpassword item')) {
    $gpo = New-GPO -Name $name -Comment 'Lab 02-03-05 audit fixture - placeholder only, never link'
    $dir = "\\$domain\SYSVOL\$domain\Policies\{$($gpo.Id)}\Machine\Preferences\Groups"
    $null = New-Item -ItemType Directory -Path $dir -Force
    $xml = @'
<?xml version="1.0" encoding="utf-8"?>
<Groups clsid="{3125E937-EB16-4b4c-9934-544FC6D24D26}">
  <User clsid="{DF5F1855-51E5-4d24-8B1A-D9BDE98BA1D1}" name="LabLocalAdmin" image="2" changed="2013-06-01 10:00:00" uid="{6F1C6E4A-1B7D-4C55-9C2E-3B9C2D9A0001}">
    <Properties action="U" newName="" fullName="" description="Legacy local admin (audit fixture)" cpassword="CHANGE_ME_LAB_ONLY" changeLogon="0" noChange="0" neverExpires="1" acctDisabled="0" userName="LabLocalAdmin"/>
  </User>
</Groups>
'@
    Set-Content -LiteralPath (Join-Path $dir 'Groups.xml') -Value $xml -Encoding UTF8
    Write-Output "Fixture written to $dir (GPO not linked)."
}
