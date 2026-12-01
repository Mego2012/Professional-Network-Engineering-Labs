<#
.SYNOPSIS
    Answers common investigation questions from the Security log (read-only).

.DESCRIPTION
    Scenario Lockout      - 4740 events: locked account and caller computer (source of bad passwords).
    Scenario FailedLogon  - 4625 events: account, status/sub-status, source address, logon type.
    Scenario GroupChange  - 4728/4732/4756: who added which member to which group.
    Scenario LogCleared   - 1102 events: who cleared the Security log.
    Uses Get-WinEvent -FilterHashtable so filtering happens at the source, and converts the
    event XML into flat objects.

.PARAMETER Scenario
    Investigation type.

.PARAMETER ComputerName
    Computer to query (DC01 / PDC emulator for lockouts, or WEC01 with -LogName ForwardedEvents).

.PARAMETER LogName
    Security (default) or ForwardedEvents.

.PARAMETER Hours
    Look-back window in hours (1-720).

.EXAMPLE
    .\Search-LabSecurityEvent.ps1 -Scenario Lockout -ComputerName DC01 -Hours 4

.EXAMPLE
    .\Search-LabSecurityEvent.ps1 -Scenario GroupChange -ComputerName WEC01 -LogName ForwardedEvents

.NOTES
    Lab: win-lab-05-04-advanced-audit-and-wef. Requires Event Log Readers or admin rights.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidateSet('Lockout', 'FailedLogon', 'GroupChange', 'LogCleared')]
    [string]$Scenario,

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$ComputerName = $env:COMPUTERNAME,

    [Parameter()]
    [ValidateSet('Security', 'ForwardedEvents')]
    [string]$LogName = 'Security',

    [Parameter()]
    [ValidateRange(1, 720)]
    [int]$Hours = 24
)

$ids = switch ($Scenario) {
    'Lockout' { 4740 }
    'FailedLogon' { 4625 }
    'GroupChange' { 4728, 4732, 4756 }
    'LogCleared' { 1102 }
}

function Get-EventDataValue {
    param([xml]$Xml, [string]$Name)
    ($Xml.Event.EventData.Data | Where-Object -FilterScript { $_.Name -eq $Name }).'#text'
}

try {
    $filter = @{ LogName = $LogName; Id = $ids; StartTime = (Get-Date).AddHours(-$Hours) }
    $found = Get-WinEvent -ComputerName $ComputerName -FilterHashtable $filter -ErrorAction Stop
}
catch [System.Exception] {
    if ($_.FullyQualifiedErrorId -match 'NoMatchingEventsFound') {
        Write-Output -InputObject "No $Scenario events in the last $Hours hours on $ComputerName ($LogName)."
        return
    }
    Write-Error -Message "Query failed: $($_.Exception.Message)"
    exit 1
}

foreach ($record in $found) {
    $xml = [xml]$record.ToXml()
    $base = [ordered]@{ TimeCreated = $record.TimeCreated; Id = $record.Id; Host = $record.MachineName }
    switch ($Scenario) {
        'Lockout' {
            $base.LockedAccount = Get-EventDataValue -Xml $xml -Name 'TargetUserName'
            $base.CallerComputer = Get-EventDataValue -Xml $xml -Name 'TargetDomainName'
        }
        'FailedLogon' {
            $base.Account = Get-EventDataValue -Xml $xml -Name 'TargetUserName'
            $base.Status = Get-EventDataValue -Xml $xml -Name 'Status'
            $base.SubStatus = Get-EventDataValue -Xml $xml -Name 'SubStatus'
            $base.LogonType = Get-EventDataValue -Xml $xml -Name 'LogonType'
            $base.SourceAddress = Get-EventDataValue -Xml $xml -Name 'IpAddress'
            $base.Workstation = Get-EventDataValue -Xml $xml -Name 'WorkstationName'
        }
        'GroupChange' {
            $base.Group = Get-EventDataValue -Xml $xml -Name 'TargetUserName'
            $base.Member = Get-EventDataValue -Xml $xml -Name 'MemberName'
            $base.ChangedBy = Get-EventDataValue -Xml $xml -Name 'SubjectUserName'
        }
        'LogCleared' {
            $base.ClearedBy = ($xml.Event.UserData.LogFileCleared.SubjectUserName)
        }
    }
    [pscustomobject]$base
}
