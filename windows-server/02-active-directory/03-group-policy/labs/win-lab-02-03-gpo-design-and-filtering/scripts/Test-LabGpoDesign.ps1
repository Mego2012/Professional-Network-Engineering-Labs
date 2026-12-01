<#
.SYNOPSIS
    Read-only checks of the lab GPO design and a resultant-set-of-policy report.

.DESCRIPTION
    Verification script for lab win-lab-02-03-gpo-design-and-filtering. Run on DC01 or
    MGMT01 with GPMC. Reports:
      * For each lab GPO: status, WMI filter, AD/SYSVOL version match, and whether
        Authenticated Users or Domain Computers can still READ it (MS16-072 check)
        and which principals have Apply.
      * Inheritance for the lab OUs.
      * Optionally an HTML RSoP for a user on a computer (Get-GPResultantSetOfPolicy).

.PARAMETER GpoName
    GPOs to check.

.PARAMETER Computer
    Computer for the RSoP report (must be reachable over WMI/RPC).

.PARAMETER User
    User for the RSoP report (DOMAIN\user).

.PARAMETER ReportPath
    HTML output path for the RSoP report.

.EXAMPLE
    .\Test-LabGpoDesign.ps1

.EXAMPLE
    .\Test-LabGpoDesign.ps1 -Computer CL01 -User CORP\aadams -ReportPath C:\Lab\rsop-aadams.html

.NOTES
    Lab: win-lab-02-03-gpo-design-and-filtering. Validation status: static review.
#>
[CmdletBinding()]
param(
    [ValidateNotNullOrEmpty()]
    [string[]]$GpoName = @('CORP-C-Baseline', 'CORP-U-Finance-Desktop', 'CORP-C-Win11-Workstations', 'CORP-C-Kiosk-Loopback'),

    [ValidateNotNullOrEmpty()]
    [string]$Computer,

    [ValidatePattern('^[A-Za-z0-9-]+\\[A-Za-z0-9._-]+$')]
    [string]$User,

    [ValidatePattern('\.html?$')]
    [string]$ReportPath = (Join-Path $PWD 'rsop.html')
)

#Requires -Modules GroupPolicy
$ErrorActionPreference = 'Stop'

foreach ($name in $GpoName) {
    $gpo = Get-GPO -Name $name -ErrorAction SilentlyContinue
    if (-not $gpo) {
        [pscustomobject]@{ Gpo = $name; Status = 'MISSING' }
        continue
    }
    $perms = Get-GPPermission -Guid $gpo.Id -All
    $readers = $perms | Where-Object { $_.Permission -in 'GpoRead', 'GpoApply', 'GpoEdit', 'GpoEditDeleteModifySecurity' }
    $computerCanRead = [bool]($readers | Where-Object { $_.Trustee.Name -in 'Authenticated Users', 'Domain Computers' })
    [pscustomobject]@{
        Gpo             = $name
        Status          = $gpo.GpoStatus
        WmiFilter       = $gpo.WmiFilter.Name
        VersionsMatch   = ($gpo.Computer.DSVersion -eq $gpo.Computer.SysvolVersion) -and ($gpo.User.DSVersion -eq $gpo.User.SysvolVersion)
        ComputerCanRead = $computerCanRead
        ApplyTo         = (($perms | Where-Object Permission -eq 'GpoApply').Trustee.Name -join ', ')
    }
}

$targets = 'OU=Corp,DC=corp,DC=example,DC=com', 'OU=Users,OU=Corp,DC=corp,DC=example,DC=com',
    'OU=Workstations,OU=Computers,OU=Corp,DC=corp,DC=example,DC=com', 'OU=Admin,DC=corp,DC=example,DC=com'
foreach ($t in $targets) {
    $inh = Get-GPInheritance -Target $t -ErrorAction SilentlyContinue
    [pscustomobject]@{ Target = $t; Blocked = $inh.GpoInheritanceBlocked; Effective = ($inh.InheritedGpoLinks.DisplayName -join ' > ') }
}

if ($Computer -and $User) {
    Get-GPResultantSetOfPolicy -Computer $Computer -User $User -ReportType Html -Path $ReportPath | Out-Null
    Write-Output "RSoP report for $User on $Computer written to $ReportPath"
}
