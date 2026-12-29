<#
.SYNOPSIS
  Lab 02-08: reproduce the BEHAVIOUR of the case on a lab Windows VM so Sysmon records it. Harmless by design.
.DESCRIPTION
  - starts PowerShell with an -EncodedCommand that only writes text and calls the lab web server
  - registers a scheduled task that runs "cmd.exe /c echo lab" (disabled by default)
  - makes N small web requests to the lab "C2" server at a fixed interval
  - creates and deletes dummy files ONLY under C:\LabChain (ransomware-like rename burst)
  Run in an elevated PowerShell on an isolated lab VM. Use -Cleanup to remove everything it created.
.EXAMPLE
  .\Invoke-LabChain.ps1 -C2Url http://10.20.10.66/api/v1/register -Beacons 6 -IntervalSeconds 20
#>
[CmdletBinding()]
param(
    [Parameter()][string]$C2Url = 'http://10.20.10.66/api/v1/register',
    [Parameter()][int]$Beacons = 6,
    [Parameter()][int]$IntervalSeconds = 20,
    [switch]$Cleanup
)
$ErrorActionPreference = 'Stop'
$root = 'C:\LabChain'
$taskName = 'Lab OneDrive Sync Helper'

if ($Cleanup) {
    Unregister-ScheduledTask -TaskName $taskName -Confirm:$false -ErrorAction SilentlyContinue
    Remove-Item -Path $root -Recurse -Force -ErrorAction SilentlyContinue
    Write-Output 'Lab chain artefacts removed.'
    return
}
if ($C2Url -notmatch '^https?://(10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.|[^/]+\.example)') {
    throw 'Refusing: the C2 URL must be a lab address.'
}

New-Item -ItemType Directory -Path "$root\share" -Force | Out-Null
1..20 | ForEach-Object { Set-Content -Path ("$root\share\ledger_{0:d2}.xlsx" -f $_) -Value "dummy ledger $_" }

# 1. Encoded PowerShell child process (what macro droppers commonly start)
$cmd = "Write-Output 'LAB SIMULATION ONLY'; Invoke-WebRequest -Uri '$C2Url' -UseBasicParsing | Out-Null"
$enc = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($cmd))
Start-Process -FilePath powershell.exe -ArgumentList "-NoP -W Hidden -EncodedCommand $enc" -Wait

# 2. Persistence-like scheduled task (harmless action, created disabled)
$action = New-ScheduledTaskAction -Execute 'cmd.exe' -Argument '/c echo lab'
$trigger = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(5) -RepetitionInterval (New-TimeSpan -Minutes 5)
Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger -Force | Out-Null
Disable-ScheduledTask -TaskName $taskName | Out-Null

# 3. Regular beacons
for ($i = 1; $i -le $Beacons; $i++) {
    try { Invoke-WebRequest -Uri $C2Url -UseBasicParsing -TimeoutSec 5 | Out-Null } catch { Write-Warning "beacon $i failed: $_" }
    Start-Sleep -Seconds $IntervalSeconds
}

# 4. Ransomware-like burst on dummy files only: write a .locked copy, delete the original, drop a note
Get-ChildItem -Path "$root\share" -Filter *.xlsx | ForEach-Object {
    $bytes = New-Object byte[] 512
    [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
    [IO.File]::WriteAllBytes("$($_.FullName).locked", $bytes)
    Remove-Item -Path $_.FullName -Force
}
Set-Content -Path "$root\share\HOW_TO_RECOVER.txt" -Value 'LAB SIMULATION - run Invoke-LabChain.ps1 -Cleanup'
Write-Output 'Lab chain complete. Review Microsoft-Windows-Sysmon/Operational.'
