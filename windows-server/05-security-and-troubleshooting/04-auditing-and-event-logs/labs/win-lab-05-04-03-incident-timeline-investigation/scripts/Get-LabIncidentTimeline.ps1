<#
.SYNOPSIS
    Builds a normalised incident timeline from local and forwarded Windows events (read-only).

.DESCRIPTION
    Queries each source (computer + log) for the event IDs that matter in a Windows intrusion:
      4625 failed logon, 4771 Kerberos pre-auth failure, 4740 lockout, 4624 logon (types 3/10 only),
      4720 user created, 4722 enabled, 4728/4732/4756 added to a privileged group, 4698 scheduled task
      created, 4688 process created, 7045 service installed, 4104 PowerShell script block,
      1102 Security log cleared, 104 System log cleared.
    Every event becomes one row: Time, Computer (from the event itself, so forwarded events keep their
    origin), Source log, Id, Category, Actor, Target, Detail. Results are sorted by time and written
    to CSV and, optionally, an HTML report. Nothing is changed.

.PARAMETER Source
    Sources as "COMPUTER|LogName", for example "WEC01|ForwardedEvents", "DC01|Security".

.PARAMETER Start
    Start of the window. Default: 24 hours ago.

.PARAMETER CsvPath
    CSV output. Default: C:\Incident\timeline.csv.

.PARAMETER HtmlPath
    Optional HTML report path.

.EXAMPLE
    .\Get-LabIncidentTimeline.ps1 -Source 'WEC01|ForwardedEvents', 'DC01|Security', 'SRV01|Security', 'SRV01|Microsoft-Windows-PowerShell/Operational' -HtmlPath C:\Incident\timeline.html

.NOTES
    Lab: win-lab-05-04-03-incident-timeline-investigation. Run on WEC01 as a member of Event Log Readers
    on every source.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^[A-Za-z0-9.-]+\|.+$')]
    [string[]]$Source,

    [Parameter()]
    [datetime]$Start = (Get-Date).AddHours(-24),

    [Parameter()]
    [ValidatePattern('\.csv$')]
    [string]$CsvPath = 'C:\Incident\timeline.csv',

    [Parameter()]
    [ValidatePattern('\.html?$')]
    [string]$HtmlPath
)

$catalog = @{
    4625 = 'Failed logon'; 4771 = 'Kerberos pre-auth failed'; 4740 = 'Account locked out'; 4624 = 'Logon'
    4720 = 'User created'; 4722 = 'User enabled'; 4728 = 'Added to global group'; 4732 = 'Added to local group'
    4756 = 'Added to universal group'; 4698 = 'Scheduled task created'; 4688 = 'Process created'
    7045 = 'Service installed'; 4104 = 'PowerShell script block'; 1102 = 'Security log cleared'; 104 = 'Event log cleared'
}
$ids = [int[]]$catalog.Keys

$rows = foreach ($s in $Source) {
    $computer, $log = $s -split '\|', 2
    # FilterHashtable accepts at most 23 IDs; split to stay safe
    $events = foreach ($chunk in @($ids[0..7], $ids[8..($ids.Count - 1)])) {
        Get-WinEvent -ComputerName $computer -ErrorAction SilentlyContinue -FilterHashtable @{ LogName = $log; Id = $chunk; StartTime = $Start }
    }
    foreach ($e in $events) {
        $xml = [xml]$e.ToXml()
        $d = @{}
        foreach ($item in $xml.Event.EventData.Data) { if ($item.Name) { $d[$item.Name] = $item.'#text' } }
        if ($e.Id -eq 4624 -and $d['LogonType'] -notin '3', '10') { continue }
        if ($e.Id -eq 4688 -and $d['NewProcessName'] -notmatch 'powershell|cmd|schtasks|net1?\.exe|wevtutil') { continue }

        $detail = switch ($e.Id) {
            { $_ -in 4625, 4771, 4624 } { "from $($d['IpAddress']) $($d['WorkstationName']) status $($d['Status']) $($d['SubStatus']) type $($d['LogonType'])" }
            { $_ -in 4728, 4732, 4756 } { "member $($d['MemberName']) -> group $($d['TargetUserName'])" }
            4698 { "task $($d['TaskName'])" }
            4688 { "$($d['NewProcessName']) $($d['CommandLine'])" }
            4104 { ("$($d['ScriptBlockText'])" -replace '\s+', ' ').Substring(0, [math]::Min(160, "$($d['ScriptBlockText'])".Length)) }
            7045 { "$($d['ServiceName']) $($d['ImagePath'])" }
            default { ($e.Message -split "`n")[0] }
        }
        [pscustomobject]@{
            Time     = $e.TimeCreated
            Computer = $xml.Event.System.Computer
            Log      = $log
            Id       = $e.Id
            Category = $catalog[$e.Id]
            Actor    = $(if ($d['SubjectUserName']) { "$($d['SubjectDomainName'])\$($d['SubjectUserName'])" } else { '' })
            Target   = $(if ($d['TargetUserName']) { $d['TargetUserName'] } else { $d['TaskName'] })
            Detail   = $detail
        }
    }
}

# forwarded and local copies of the same event appear twice - keep one
$timeline = $rows | Sort-Object -Property Time, Computer, Id, Detail -Unique
New-Item -Path (Split-Path -Path $CsvPath -Parent) -ItemType Directory -Force | Out-Null
$timeline | Export-Csv -Path $CsvPath -NoTypeInformation -Encoding UTF8
if ($HtmlPath) {
    $timeline | ConvertTo-Html -Title 'Incident timeline' -PreContent "<h1>Incident timeline from $Start</h1>" |
        Set-Content -Path $HtmlPath -Encoding UTF8
}
$timeline
