#Requires -Version 5.1
<#
.SYNOPSIS
    Shows the AD site and the DFS referrals a client receives (lab 04-02-02, run on CL-BR1).

.DESCRIPTION
    Prints nltest /dsgetsite, optionally flushes the referral cache (dfsutil, part of RSAT File Services tools),
    opens each namespace folder to obtain a referral and then lists the client's referral cache (dfsutil cache
    referral). The first target of each referral should be in the client's own site, then by site cost.

.PARAMETER Namespace
    Namespace root (default \\corp.example.com\Corp).

.PARAMETER Flush
    Flush the referral cache first.

.EXAMPLE
    .\Test-LabDfsReferral.ps1 -Flush

.NOTES
    Lab: win-lab-04-02-02-multisite-dfs-hub-spoke-readonly. Static review only - not executed on an emulator.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$Namespace = '\\corp.example.com\Corp',
    [switch]$Flush
)

Write-Output "AD site: $(& nltest.exe /dsgetsite | Select-Object -First 1)"
$dfsutil = Get-Command dfsutil.exe -ErrorAction SilentlyContinue
if (-not $dfsutil) { Write-Warning 'dfsutil.exe not found - install RSAT: File Services Tools; use the DFS tab in Explorer instead.' }

if ($Flush -and $dfsutil -and $PSCmdlet.ShouldProcess('DFS referral cache', 'Flush')) {
    & dfsutil.exe cache referral flush | Out-Null
}

foreach ($f in 'Projects', 'Policies') {
    $p = "$Namespace\$f"
    [pscustomobject]@{ Path = $p; Reachable = (Test-Path -Path $p) }
}

if ($dfsutil) { & dfsutil.exe cache referral }
