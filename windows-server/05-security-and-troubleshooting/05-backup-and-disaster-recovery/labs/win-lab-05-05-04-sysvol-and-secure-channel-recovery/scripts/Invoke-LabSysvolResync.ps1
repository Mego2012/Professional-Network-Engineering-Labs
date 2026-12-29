#Requires -RunAsAdministrator
#Requires -Modules ActiveDirectory
<#
.SYNOPSIS
    SYSVOL (DFSR) non-authoritative or authoritative resynchronisation helper - win-lab-05-05-04 / 05-05-05.
.DESCRIPTION
    Implements the documented msDFSR-Enabled / msDFSR-Options procedure step by step and pauses between steps so the
    learner can check events (4114 disabled, 4602 authoritative initialised, 4614/4604 non-authoritative initialised).
      -Mode NonAuthoritative -Target DC02         : resync DC02 from a healthy partner
      -Mode Authoritative -Primary DC01 -Others DC02: DC01 becomes the source for all (use only if SYSVOL is bad everywhere)
    Supports -WhatIf. Lab domain only.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)] [ValidateSet('NonAuthoritative', 'Authoritative')] [string] $Mode,
    [string] $Target,
    [string] $Primary,
    [string[]] $Others = @()
)
$ErrorActionPreference = 'Stop'
$domainDn = (Get-ADDomain).DistinguishedName

function Get-SubDn([string] $Dc) {
    $comp = (Get-ADDomainController -Identity $Dc).ComputerObjectDN
    "CN=SYSVOL Subscription,CN=Domain System Volume,CN=DFSR-LocalSettings,$comp"
}
function Set-Sub([string] $Dc, [bool] $Enabled, [int] $Options = -1) {
    $dn = Get-SubDn $Dc
    $rep = @{ 'msDFSR-Enabled' = $Enabled }
    if ($Options -ge 0) { $rep['msDFSR-Options'] = $Options }
    if ($PSCmdlet.ShouldProcess($dn, "Set $($rep.Keys -join ', ')")) { Set-ADObject $dn -Replace $rep }
}
function Sync-All { if ($PSCmdlet.ShouldProcess($domainDn, 'repadmin /syncall')) { repadmin.exe /syncall /AdeP | Out-Null } }
function Wait-Learner([string] $Message) { Read-Host "$Message - press Enter to continue" | Out-Null }

switch ($Mode) {
    'NonAuthoritative' {
        if (-not $Target) { throw '-Target is required.' }
        Set-Sub $Target $false; Sync-All
        Invoke-Command -ComputerName $Target { dfsrdiag.exe pollad | Out-Null }
        Wait-Learner "Check DFS Replication log on $Target for event 4114"
        Set-Sub $Target $true; Sync-All
        Invoke-Command -ComputerName $Target { dfsrdiag.exe pollad | Out-Null }
        Write-Output "Wait for events 4614 then 4604 on $Target."
    }
    'Authoritative' {
        if (-not $Primary) { throw '-Primary is required.' }
        Set-Sub $Primary $false 1
        foreach ($o in $Others) { Set-Sub $o $false }
        Sync-All
        foreach ($dc in @($Primary) + $Others) { if ($PSCmdlet.ShouldProcess($dc, 'Stop DFSR')) { Invoke-Command -ComputerName $dc { Stop-Service DFSR } } }
        if ($PSCmdlet.ShouldProcess($Primary, 'Start DFSR')) { Invoke-Command -ComputerName $Primary { Start-Service DFSR } }
        Wait-Learner "Check event 4114 on $Primary"
        Set-Sub $Primary $true; Sync-All
        Invoke-Command -ComputerName $Primary { dfsrdiag.exe pollad | Out-Null }
        Wait-Learner "Check event 4602 on $Primary"
        foreach ($o in $Others) {
            if ($PSCmdlet.ShouldProcess($o, 'Start DFSR')) { Invoke-Command -ComputerName $o { Start-Service DFSR } }
            Set-Sub $o $true
        }
        Sync-All
        foreach ($o in $Others) { Invoke-Command -ComputerName $o { dfsrdiag.exe pollad | Out-Null } }
        Write-Output 'Wait for events 4614 and 4604 on the other DCs.'
    }
}
