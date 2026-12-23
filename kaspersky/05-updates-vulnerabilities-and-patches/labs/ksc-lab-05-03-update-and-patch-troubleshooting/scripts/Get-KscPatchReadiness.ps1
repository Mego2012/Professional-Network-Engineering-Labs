<#
.SYNOPSIS
    Client-side, read-only checks that explain why KES databases are outdated or why a KSC patch
    task did not install updates on this device.

.DESCRIPTION
    Checks:
      * Network Agent (klnagent) and KES (avp) services, and the Windows Security Center state of
        the anti-virus product (productState decoded into Enabled / UpToDate).
      * Windows Update policy values (WUServer, UseWUServer, NoAutoUpdate) from
        HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate - values here come from a GPO or
        from Network Agent when KSC manages Windows Update; compare with the KSC design.
      * Reachability of the configured WSUS URL (if any).
      * Windows Update service (wuauserv) start type and state.
      * Pending reboot flags.
      * Free space on the system drive and the five most recent hotfixes.
    Nothing is changed.

.EXAMPLE
    .\Get-KscPatchReadiness.ps1 | Format-List

.NOTES
    Lab: ksc-lab-05-03-update-and-patch-troubleshooting. Validation status: static review.
    productState decoding is the widely used, undocumented interpretation of the Security
    Center value; treat it as a hint and confirm the database date in KSC.
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$out = [ordered]@{ ComputerName = $env:COMPUTERNAME }

foreach ($n in 'klnagent', 'avp', 'wuauserv') {
    $s = Get-Service -Name $n -ErrorAction SilentlyContinue
    $out["Service_$n"] = if ($s) { '{0} ({1})' -f $s.Status, $s.StartType } else { 'not installed' }
}

$av = Get-CimInstance -Namespace root/SecurityCenter2 -ClassName AntiVirusProduct -ErrorAction SilentlyContinue
$out.AntiVirus = if ($av) {
    ($av | ForEach-Object {
            $hex = '{0:x6}' -f [int]$_.productState
            '{0} [enabled={1}, upToDate={2}]' -f $_.displayName, ($hex.Substring(2, 2) -in @('10', '11')), ($hex.Substring(4, 2) -eq '00')
        }) -join '; '
}
else { 'no AntiVirusProduct entries' }

$wuKey = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'
$wu = Get-ItemProperty -Path $wuKey -ErrorAction SilentlyContinue
$au = Get-ItemProperty -Path "$wuKey\AU" -ErrorAction SilentlyContinue
$out.WUServer = if ($wu -and $wu.PSObject.Properties['WUServer']) { $wu.WUServer } else { $null }
$out.UseWUServer = if ($au -and $au.PSObject.Properties['UseWUServer']) { $au.UseWUServer } else { $null }
$out.NoAutoUpdate = if ($au -and $au.PSObject.Properties['NoAutoUpdate']) { $au.NoAutoUpdate } else { $null }
if ($out.WUServer) {
    $uri = [uri]$out.WUServer
    $out.WUServerReachable = (Test-NetConnection -ComputerName $uri.Host -Port $uri.Port -WarningAction SilentlyContinue).TcpTestSucceeded
}

$pending = @()
if (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending') { $pending += 'CBS' }
if (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired') { $pending += 'WindowsUpdate' }
$out.PendingReboot = if ($pending) { $pending -join ', ' } else { 'none' }

$sys = Get-Volume -DriveLetter $env:SystemDrive.TrimEnd(':')
$out.SystemDriveFreeGB = [math]::Round($sys.SizeRemaining / 1GB, 1)
$out.RecentHotfixes = (Get-HotFix | Sort-Object -Property InstalledOn -Descending -ErrorAction SilentlyContinue |
        Select-Object -First 5 | ForEach-Object { '{0} {1:yyyy-MM-dd}' -f $_.HotFixID, $_.InstalledOn }) -join ', '

[pscustomobject]$out
