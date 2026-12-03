<#
.SYNOPSIS
    Shows which update source the Windows Update agent on this device uses and who
    configured it (GPO/WSUS or Kaspersky Network Agent policy), plus recent patch state.

.DESCRIPTION
    Read-only. Reports:
      * Policy values under HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate and \AU
        (WUServer, WUStatusServer, UseWUServer, NoAutoUpdate, AUOptions)
      * Resultant Set of Policy: GPOs applied to the computer that contain Windows Update
        settings (from gpresult XML), to tell a WSUS GPO apart from settings written by
        another management agent
      * Windows Update service (wuauserv) state and the Network Agent service state
      * The five most recently installed updates (Get-HotFix)
    If WUServer points to the Administration Server while a WSUS GPO also exists, two systems
    compete for the same setting - pick one owner.

.PARAMETER AdministrationServer
    Name or address of the KSC Administration Server, used to classify WUServer.

.EXAMPLE
    .\Get-WindowsUpdateSourceState.ps1

.NOTES
    Lab: ksc-lab-05-01-update-repository-and-patching. Validation status: static review.
#>
[CmdletBinding()]
param(
    [string]$AdministrationServer = 'KSC01'
)

$ErrorActionPreference = 'Stop'
$base = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'

$wu = Get-ItemProperty -Path $base -ErrorAction SilentlyContinue
$au = Get-ItemProperty -Path "$base\AU" -ErrorAction SilentlyContinue
$state = [pscustomobject]@{
    WUServer       = $wu.WUServer
    WUStatusServer = $wu.WUStatusServer
    UseWUServer    = $au.UseWUServer
    NoAutoUpdate   = $au.NoAutoUpdate
    AUOptions      = $au.AUOptions
    Source         = if (-not $wu.WUServer -or $au.UseWUServer -ne 1) { 'Microsoft Update (no internal server)' }
                     elseif ($wu.WUServer -match [regex]::Escape($AdministrationServer)) { 'KSC Administration Server' }
                     else { 'Other internal server (WSUS?)' }
}
Write-Output '=== Windows Update policy values ==='
$state | Format-List | Out-String | Write-Output

Write-Output '=== GPOs with Windows Update settings (gpresult) ==='
$xmlPath = Join-Path -Path $env:TEMP -ChildPath ('gpresult-{0}.xml' -f [guid]::NewGuid().ToString('N'))
try {
    gpresult.exe /scope computer /x $xmlPath /f | Out-Null
    [xml]$rsop = Get-Content -LiteralPath $xmlPath -Raw
    $nodes = $rsop.SelectNodes("//*[local-name()='Policy' and contains(*[local-name()='Category'], 'Windows Update')]")
    if ($nodes.Count) {
        $nodes | ForEach-Object {
            $name = $_.SelectSingleNode("*[local-name()='Name']").InnerText
            $gpo = $_.SelectSingleNode("*[local-name()='GPO']/*[local-name()='Name']").InnerText
            '{0}  <-  GPO: {1}' -f $name, $gpo
        } | Sort-Object -Unique | Write-Output
    }
    else { 'No Windows Update settings delivered by Group Policy.' | Write-Output }
}
catch { Write-Warning "gpresult failed: $($_.Exception.Message) (run elevated)" }
finally { Remove-Item -LiteralPath $xmlPath -ErrorAction SilentlyContinue }

Write-Output "`n=== Services ==="
foreach ($n in 'wuauserv', 'klnagent') {
    $s = Get-Service -Name $n -ErrorAction SilentlyContinue
    '{0,-10} {1} {2}' -f $n, $(if ($s) { $s.Status } else { 'NotInstalled' }), $s.StartType | Write-Output
}

Write-Output "`n=== Last installed updates ==="
Get-HotFix | Where-Object InstalledOn | Sort-Object InstalledOn -Descending | Select-Object -First 5 HotFixID, Description, InstalledOn |
    Format-Table -AutoSize | Out-String | Write-Output

if ($state.Source -eq 'KSC Administration Server' -and $nodes -and $nodes.Count) {
    Write-Warning 'WUServer points to KSC but Group Policy also configures Windows Update. Choose one owner.'
}
