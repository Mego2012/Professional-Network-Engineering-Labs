<#
.SYNOPSIS
    Collects read-only Arc, extension, Machine Configuration and Windows Update evidence on a server into one folder.

.DESCRIPTION
    Lab win-lab-06-02-07-arc-and-wac-management-fault-hunt (learner tool). Run elevated on each Arc server. Writes
    C:\ArcLab\health-<computer>-<timestamp>\ with:
      agent-show.txt, agent-check.txt, agent-config.txt   azcmagent show / check / config list
      services.csv                                        himds, GCArcService, ExtensionService, wuauserv
      himds.log.tail, gc_agent.log.tail                   last 60 lines of the agent and Machine Configuration logs
      extension-logs.txt                                  newest extension log files with their last lines
      windowsupdate-policy.txt                            HKLM ...\WindowsUpdate and \AU policy values, WSUS settings
      summary.txt                                         one line per check with OK/CHECK
    Nothing is changed.

.PARAMETER Location
    Azure region for azcmagent check. Default westeurope.

.EXAMPLE
    .\Get-LabArcHealthReport.ps1

.NOTES
    Lab: win-lab-06-02-07-arc-and-wac-management-fault-hunt. Validation status: static review - not executed.
#>
[CmdletBinding()]
param(
    [ValidateNotNullOrEmpty()]
    [string]$Location = 'westeurope'
)

$agent = Join-Path $env:ProgramFiles 'AzureConnectedMachineAgent\azcmagent.exe'
$out = "C:\ArcLab\health-$env:COMPUTERNAME-$(Get-Date -Format yyyyMMdd-HHmmss)"
$null = New-Item -ItemType Directory -Path $out -Force
$summary = [System.Collections.Generic.List[string]]::new()

& $agent show 2>&1 | Out-File "$out\agent-show.txt"
& $agent check --location $Location 2>&1 | Out-File "$out\agent-check.txt"
& $agent config list 2>&1 | Out-File "$out\agent-config.txt"

$status = Select-String -Path "$out\agent-show.txt" -Pattern 'Agent Status\s*:\s*(\S+)' | Select-Object -First 1
$summary.Add("Agent status: $(if ($status) { $status.Matches[0].Groups[1].Value } else { 'unknown' })")
$cfg = Get-Content "$out\agent-config.txt" -Raw
foreach ($k in 'proxy.url', 'extensions.allowlist', 'extensions.blocklist', 'extensions.enabled', 'guestconfiguration.enabled', 'incomingconnections.enabled', 'config.mode') {
    $m = [regex]::Match($cfg, "(?im)^\s*$([regex]::Escape($k))\s*[:=]?\s*(.*)$")
    if ($m.Success -and $m.Groups[1].Value.Trim()) { $summary.Add("CHECK  $k = $($m.Groups[1].Value.Trim())") }
}

Get-Service himds, GCArcService, ExtensionService, wuauserv -ErrorAction SilentlyContinue |
    Select-Object Name, Status, StartType | Export-Csv "$out\services.csv" -NoTypeInformation
Get-Service himds, GCArcService, ExtensionService -ErrorAction SilentlyContinue | Where-Object Status -ne 'Running' |
    ForEach-Object { $summary.Add("CHECK  service $($_.Name) is $($_.Status)") }

$logs = @{
    'himds.log.tail'    = "$env:ProgramData\AzureConnectedMachineAgent\Log\himds.log"
    'gc_agent.log.tail' = "$env:ProgramData\GuestConfig\arc_policy_logs\gc_agent.log"
}
foreach ($l in $logs.GetEnumerator()) {
    if (Test-Path $l.Value) { Get-Content $l.Value -Tail 60 | Out-File (Join-Path $out $l.Key) }
    else { $summary.Add("CHECK  log missing: $($l.Value)") }
}
$extLogs = Get-ChildItem "$env:ProgramData\GuestConfig\extension_logs" -Recurse -File -ErrorAction SilentlyContinue |
    Sort-Object LastWriteTime -Descending | Select-Object -First 5
$extLogs | ForEach-Object { "=== $($_.FullName) ($($_.LastWriteTime))"; Get-Content $_.FullName -Tail 15 } | Out-File "$out\extension-logs.txt"

$wu = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'
@(
    Get-ItemProperty -Path $wu -ErrorAction SilentlyContinue | Select-Object WUServer, WUStatusServer, DoNotConnectToWindowsUpdateInternetLocations
    Get-ItemProperty -Path "$wu\AU" -ErrorAction SilentlyContinue | Select-Object NoAutoUpdate, AUOptions, ScheduledInstallDay, ScheduledInstallTime, UseWUServer
) | Format-List | Out-File "$out\windowsupdate-policy.txt"
$auOpt = (Get-ItemProperty -Path "$wu\AU" -Name AUOptions -ErrorAction SilentlyContinue).AUOptions
if ($auOpt -eq 4) { $summary.Add('CHECK  Windows Update policy AUOptions=4 (automatic scheduled install) competes with Update Manager schedules') }

$summary | Out-File "$out\summary.txt"
Write-Output "Report written to $out"
$summary
