<#
.SYNOPSIS
    Hunting queries for lab 03-04: summarise suspicious Windows events from the last -Hours.
.DESCRIPTION
    Read-only. Counts failed logons by account and source, lists new accounts, group changes,
    new services and scheduled tasks, cleared logs, Defender detections, and Sysmon DNS queries
    and network connections from script hosts.
.EXAMPLE
    .\Get-LabSecurityEvents.ps1 -Hours 4
#>
[CmdletBinding()]
param([int]$Hours = 24)

$since = (Get-Date).AddHours(-$Hours)
function Get-Ev([string]$Log, [int[]]$Id) {
    Get-WinEvent -FilterHashtable @{ LogName = $Log; Id = $Id; StartTime = $since } -ErrorAction SilentlyContinue
}
function Get-Field($LogEvent, [string]$Name) {
    ([xml]$LogEvent.ToXml()).Event.EventData.Data | Where-Object Name -eq $Name | Select-Object -ExpandProperty '#text'
}

'== 4625 failed logons by account and source =='
Get-Ev 'Security' 4625 | ForEach-Object {
    [pscustomobject]@{ Account = Get-Field $_ 'TargetUserName'; Source = Get-Field $_ 'IpAddress'; LogonType = Get-Field $_ 'LogonType' }
} | Group-Object Account, Source, LogonType | Sort-Object Count -Descending | Select-Object Count, Name | Format-Table -AutoSize

'== Account and group changes (4720 created, 4726 deleted, 4732 added to local group) =='
Get-Ev 'Security' 4720, 4726, 4732 | Select-Object TimeCreated, Id, @{n = 'Target'; e = { Get-Field $_ 'TargetUserName' } }, @{n = 'By'; e = { Get-Field $_ 'SubjectUserName' } } | Format-Table -AutoSize

'== New scheduled tasks (4698) and services (7045) =='
Get-Ev 'Security' 4698 | Select-Object TimeCreated, @{n = 'Task'; e = { Get-Field $_ 'TaskName' } } | Format-Table -AutoSize
Get-Ev 'System' 7045 | Select-Object TimeCreated, @{n = 'Service'; e = { Get-Field $_ 'ServiceName' } }, @{n = 'Path'; e = { Get-Field $_ 'ImagePath' } } | Format-Table -AutoSize

'== Audit log cleared (1102) =='
Get-Ev 'Security' 1102 | Select-Object TimeCreated, Id | Format-Table -AutoSize

'== Defender detections (1116) and protection changes (5001, 5007) =='
Get-Ev 'Microsoft-Windows-Windows Defender/Operational' 1116, 5001, 5007 | Select-Object TimeCreated, Id, Message | Format-List

'== Sysmon DNS queries (22), top names =='
Get-Ev 'Microsoft-Windows-Sysmon/Operational' 22 | ForEach-Object { Get-Field $_ 'QueryName' } |
    Group-Object | Sort-Object Count -Descending | Select-Object -First 15 Count, Name | Format-Table -AutoSize

'== Sysmon network connections (3) from script hosts =='
Get-Ev 'Microsoft-Windows-Sysmon/Operational' 3 | ForEach-Object {
    [pscustomobject]@{ Time = $_.TimeCreated; Image = Get-Field $_ 'Image'; Dest = Get-Field $_ 'DestinationIp'; Port = Get-Field $_ 'DestinationPort' }
} | Group-Object Image, Dest, Port | Sort-Object Count -Descending | Select-Object Count, Name | Format-Table -AutoSize
