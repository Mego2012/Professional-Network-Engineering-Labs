<#
.SYNOPSIS
    Summarises the most recent Group Policy processing cycles on a client from the Group Policy operational log.

.DESCRIPTION
    Implements Task 1 of lab win-lab-02-03-03-gpo-troubleshooting. Reads
    Microsoft-Windows-GroupPolicy/Operational, groups events by ActivityId (one ID per processing cycle) and returns
    per cycle: start time, computer or user cycle, DC used, link speed / slow-link decision, loopback mode,
    applied and filtered GPO lists, CSE errors and total duration, using the event message text (language of the
    OS; English event text assumed for the keyword matches). Read-only.
    Common IDs: 4000/4001 start (computer/user), 5017/5016 durations, 5308 DC selected, 5314 bandwidth / slow link,
    5312 applicable GPOs, 5313 filtered-out GPOs, 4016/5016/6016/7016 CSE start/end/warning/error, 8000/8001 end.

.PARAMETER ComputerName
    Client to read. Default local computer.

.PARAMETER Cycles
    Number of recent cycles. Default 4.

.EXAMPLE
    .\Get-LabGpoProcessingLog.ps1 -Cycles 2 | Format-List

.NOTES
    Lab: win-lab-02-03-03-gpo-troubleshooting. Validation status: static review - not executed.
#>
[CmdletBinding()]
param(
    [ValidateNotNullOrEmpty()]
    [string]$ComputerName = $env:COMPUTERNAME,

    [ValidateRange(1, 50)]
    [int]$Cycles = 4
)

$events = Get-WinEvent -ComputerName $ComputerName -LogName 'Microsoft-Windows-GroupPolicy/Operational' -MaxEvents 2000
$groups = $events | Where-Object ActivityId | Group-Object { $_.ActivityId.Guid } |
    Sort-Object { ($_.Group | Measure-Object TimeCreated -Minimum).Minimum } -Descending | Select-Object -First $Cycles

foreach ($g in $groups) {
    $e = $g.Group | Sort-Object TimeCreated
    $msg = { param($id) ($e | Where-Object Id -EQ $id | Select-Object -First 1).Message }
    $start = $e | Where-Object Id -In 4000, 4001, 4004, 4005, 4006 | Select-Object -First 1
    [pscustomobject]@{
        Start       = $e[0].TimeCreated
        Cycle       = if ($start.Id -in 4001, 4005) { 'User' } else { 'Computer' }
        DC          = ((& $msg 5308) -split "`n" | Select-String 'Domain Controller' | Select-Object -First 1) -replace '\s+', ' '
        LinkSpeed   = ((& $msg 5314) -split "`n" | Where-Object { $_ -match 'slow|bandwidth|kbps' }) -join ' '
        Loopback    = ($e | Where-Object { $_.Message -match 'loopback' } | Select-Object -First 1).Message -replace '\s+', ' '
        Applicable  = (& $msg 5312) -replace '\s+', ' '
        FilteredOut = (& $msg 5313) -replace '\s+', ' '
        CseErrors   = ($e | Where-Object Id -In 7016, 7017, 7320, 1058, 1030 | ForEach-Object { "$($_.Id): " + ($_.Message -split "`n")[0] }) -join ' | '
        End         = ($e | Select-Object -Last 1).TimeCreated
    }
}
