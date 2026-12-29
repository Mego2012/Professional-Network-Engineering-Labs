<#
.SYNOPSIS
    Lab 05-02: collect a diff-friendly server profile on Windows Server (CCNA Cybersecurity 5.8).
.DESCRIPTION
    Read-only. Sections: listening ports, logged-on users and service accounts, running processes,
    running services and scheduled tasks, installed applications. Run in an elevated PowerShell 5.1/7.
.EXAMPLE
    .\Get-ServerProfile.ps1 | Out-File -Encoding utf8 "profile-$env:COMPUTERNAME-$(Get-Date -Format yyyyMMdd).txt"
#>
[CmdletBinding()]
param()

function Write-Section([string]$Name) { "`n### $Name" }

"# server profile host=$env:COMPUTERNAME collected_utc=$((Get-Date).ToUniversalTime().ToString('s'))Z"

Write-Section 'listening-ports (proto local-address:port process)'
$procs = @{}
Get-Process | ForEach-Object { $procs[$_.Id] = $_.ProcessName }
Get-NetTCPConnection -State Listen | ForEach-Object {
    "tcp {0}:{1} {2}" -f $_.LocalAddress, $_.LocalPort, $procs[[int]$_.OwningProcess]
} | Sort-Object -Unique
Get-NetUDPEndpoint | ForEach-Object {
    "udp {0}:{1} {2}" -f $_.LocalAddress, $_.LocalPort, $procs[[int]$_.OwningProcess]
} | Sort-Object -Unique

Write-Section 'logged-in-users (interactive and RDP sessions)'
# quser returns an error when nobody is logged on; that is a valid, empty result
try { quser 2>$null } catch { 'no interactive sessions' }

Write-Section 'service-accounts (service name -> start account)'
Get-CimInstance Win32_Service | Where-Object State -eq 'Running' |
    ForEach-Object { "{0} -> {1}" -f $_.Name, $_.StartName } | Sort-Object

Write-Section 'running-processes (user process, deduplicated)'
Get-Process -IncludeUserName -ErrorAction SilentlyContinue |
    ForEach-Object { "{0} {1}" -f $_.UserName, $_.ProcessName } | Sort-Object -Unique

Write-Section 'running-tasks: scheduled tasks (enabled, non-Microsoft path)'
Get-ScheduledTask | Where-Object { $_.State -ne 'Disabled' -and $_.TaskPath -notlike '\Microsoft\*' } |
    ForEach-Object {
        $action = ($_.Actions | ForEach-Object { "$($_.Execute) $($_.Arguments)".Trim() }) -join '; '
        "{0}{1} runas={2} action={3}" -f $_.TaskPath, $_.TaskName, $_.Principal.UserId, $action
    } | Sort-Object

Write-Section 'applications (DisplayName DisplayVersion from the Uninstall keys)'
$keys = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
Get-ItemProperty -Path $keys -ErrorAction SilentlyContinue | Where-Object DisplayName |
    ForEach-Object { "{0} {1}" -f $_.DisplayName, $_.DisplayVersion } | Sort-Object -Unique
