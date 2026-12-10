#Requires -Version 5.1
<#
.SYNOPSIS
    Summarises dropped packets from pfirewall.log and WFP audit events 5152/5157 (read-only).

.DESCRIPTION
    Parses the W3C-style Windows Firewall log (fields: date time action protocol src-ip dst-ip src-port
    dst-port ...), keeps DROP lines newer than -Minutes and groups them by source, protocol, destination
    port and path (SEND = outbound, RECEIVE = inbound). Then counts Security events 5152 (packet dropped)
    and 5157 (connection blocked) in the same window. Run elevated.

.PARAMETER Minutes
    Time window (default 60).

.PARAMETER LogPath
    Firewall log path (default %systemroot%\system32\LogFiles\Firewall\pfirewall.log).

.EXAMPLE
    .\Get-LabFirewallLogSummary.ps1 -Minutes 15

.NOTES
    Lab: win-lab-03-04-02-role-based-firewall-policy (also used in 03-04-03). Static review only.
#>
[CmdletBinding()]
param(
    [ValidateRange(1, 10080)]
    [int]$Minutes = 60,
    [string]$LogPath = "$env:SystemRoot\system32\LogFiles\Firewall\pfirewall.log"
)

$since = (Get-Date).AddMinutes(-$Minutes)

if (Test-Path -Path $LogPath) {
    Get-Content -Path $LogPath | Where-Object { $_ -match '^\d{4}-\d{2}-\d{2} ' } | ForEach-Object {
        $f = $_ -split ' '
        $time = [datetime]::ParseExact("$($f[0]) $($f[1])", 'yyyy-MM-dd HH:mm:ss', $null)
        if ($f[2] -eq 'DROP' -and $time -ge $since) {
            [pscustomobject]@{ Source = $f[4]; Destination = $f[5]; Protocol = $f[3]; DstPort = $f[7]; Path = $f[-1] }
        }
    } | Group-Object Source, Destination, Protocol, DstPort, Path | Sort-Object Count -Descending |
        Select-Object Count, @{ n = 'Flow'; e = { $_.Name } } | Format-Table -AutoSize
}
else {
    Write-Warning "$LogPath not found - is LogBlocked enabled for the active profile? (Get-NetConnectionProfile)"
}

foreach ($id in 5152, 5157) {
    $n = @(Get-WinEvent -FilterHashtable @{ LogName = 'Security'; Id = $id; StartTime = $since } -ErrorAction SilentlyContinue).Count
    Write-Output "Event $id in the last $Minutes minutes: $n"
}
