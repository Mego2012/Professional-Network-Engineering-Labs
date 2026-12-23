<#
.SYNOPSIS
    Collect volatile data and event logs from a Windows endpoint in order of volatility (lab 05-03).
.DESCRIPTION
    Read-only collection to -OutputPath (use a separate evidence disk/share): date/time and time zone,
    network connections with processes, ARP cache, DNS cache, processes with command lines, logged-on
    sessions, services, scheduled tasks, then exports of the Security, System, Application and
    Sysmon logs with wevtutil (EVTX). Writes a SHA-256 manifest. Run elevated.
.EXAMPLE
    .\Export-LabEvidence.ps1 -OutputPath E:\case-2026-001\CL01
#>
[CmdletBinding()]
param([Parameter(Mandatory)][string]$OutputPath)

New-Item -Path $OutputPath -ItemType Directory -Force | Out-Null
function Save([string]$Name, [scriptblock]$Block) {
    $f = Join-Path $OutputPath "$Name.txt"
    "# collected $((Get-Date).ToUniversalTime().ToString('o')) on $env:COMPUTERNAME" | Out-File -FilePath $f
    & $Block | Out-File -FilePath $f -Append -Width 300
}

Save '00-time' { Get-Date; [System.TimeZoneInfo]::Local; w32tm /query /status }
Save '01-netconns' { Get-NetTCPConnection | Select-Object LocalAddress, LocalPort, RemoteAddress, RemotePort, State, OwningProcess | Format-Table -AutoSize }
Save '02-arp' { Get-NetNeighbor -AddressFamily IPv4 | Format-Table -AutoSize }
Save '03-dnscache' { Get-DnsClientCache | Format-Table -AutoSize }
Save '04-processes' { Get-CimInstance Win32_Process | Select-Object ProcessId, ParentProcessId, Name, CommandLine, CreationDate | Format-Table -AutoSize -Wrap }
Save '05-sessions' { query user 2>&1; Get-CimInstance Win32_LogonSession | Select-Object LogonId, LogonType, StartTime | Format-Table -AutoSize }
Save '06-services' { Get-CimInstance Win32_Service | Select-Object Name, State, StartMode, StartName, PathName | Format-Table -AutoSize -Wrap }
Save '07-tasks' { Get-ScheduledTask | Select-Object TaskPath, TaskName, State | Format-Table -AutoSize }

foreach ($log in 'Security', 'System', 'Application', 'Microsoft-Windows-Sysmon/Operational') {
    $file = Join-Path $OutputPath (($log -replace '[/ ]', '_') + '.evtx')
    wevtutil epl $log $file 2>$null
}

Get-ChildItem -LiteralPath $OutputPath -File | Where-Object Name -ne 'MANIFEST-sha256.csv' |
    Get-FileHash -Algorithm SHA256 | Select-Object Hash, @{n = 'File'; e = { Split-Path $_.Path -Leaf } } |
    Export-Csv -Path (Join-Path $OutputPath 'MANIFEST-sha256.csv') -NoTypeInformation
"Collected to $OutputPath"
