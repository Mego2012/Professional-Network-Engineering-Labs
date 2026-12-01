<#
.SYNOPSIS
    Summarises key security events and top error sources across servers into CSV and HTML.

.DESCRIPTION
    Uses Get-WinEvent -FilterHashtable (filtering at the source) to collect, for each computer:
      - counts of key Security events: 4624 (logon), 4625 (failed logon), 4740 (lockout),
        4720 (user created), 4728/4732/4756 (member added to security group), 4768/4769/4771
        (Kerberos), 1102 (Security log cleared),
      - the top N providers of Critical/Error/Warning events in the System and Application logs.
    Writes EventSummary-<timestamp>-security.csv, -sources.csv and an HTML report.
    Event 1102 or any group-membership change is flagged Critical / Warning in the report.

.PARAMETER ComputerName
    Computers to query (domain controllers for Kerberos/lockout events).

.PARAMETER Hours
    Look-back window (1-720 hours).

.PARAMETER Top
    Number of top error sources per computer (1-50).

.PARAMETER Credential
    Optional alternate credentials.

.PARAMETER OutputFolder
    Report folder. Default: reports next to the script.

.EXAMPLE
    .\Get-AcademyEventLogSummary.ps1 -ComputerName DC01, DC02 -Hours 24 -WhatIf

.EXAMPLE
    .\Get-AcademyEventLogSummary.ps1 -ComputerName (Get-Content .\sample-data\servers.txt) -Hours 168 -Top 5

.NOTES
    Requires Event Log Readers membership (or local admin) on the targets and the Remote Event
    Log Management firewall rules (or WinRM). Read-only; -WhatIf skips writing report files.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [ValidatePattern('^[A-Za-z0-9.-]{1,253}$')]
    [string[]]$ComputerName = @($env:COMPUTERNAME),

    [Parameter()]
    [ValidateRange(1, 720)]
    [int]$Hours = 24,

    [Parameter()]
    [ValidateRange(1, 50)]
    [int]$Top = 10,

    [Parameter()]
    [System.Management.Automation.PSCredential]
    [System.Management.Automation.Credential()]
    $Credential = [System.Management.Automation.PSCredential]::Empty,

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$OutputFolder = (Join-Path -Path $PSScriptRoot -ChildPath 'reports')
)

Import-Module -Name (Join-Path -Path $PSScriptRoot -ChildPath 'AcademyCommon.psm1') -Force -ErrorAction Stop

$keyEvents = [ordered]@{
    4624 = 'Successful logon'
    4625 = 'Failed logon'
    4740 = 'Account locked out'
    4720 = 'User account created'
    4728 = 'Member added to global group'
    4732 = 'Member added to domain local group'
    4756 = 'Member added to universal group'
    4768 = 'Kerberos TGT requested'
    4769 = 'Kerberos service ticket requested'
    4771 = 'Kerberos pre-authentication failed'
    1102 = 'Security log cleared'
}
$start = (Get-Date).AddHours(-$Hours)
$security = [System.Collections.Generic.List[object]]::new()
$sources = [System.Collections.Generic.List[object]]::new()

function Get-FilteredEvent {
    param([string]$Computer, [hashtable]$Filter)
    $p = @{ ComputerName = $Computer; FilterHashtable = $Filter; ErrorAction = 'Stop' }
    if ($Credential -ne [System.Management.Automation.PSCredential]::Empty) { $p.Credential = $Credential }
    try {
        Get-WinEvent @p
    }
    catch {
        if ($_.FullyQualifiedErrorId -notmatch 'NoMatchingEventsFound') { throw }
    }
}

foreach ($computer in $ComputerName) {
    Write-Verbose -Message "Querying $computer since $start"
    try {
        $records = @(Get-FilteredEvent -Computer $computer -Filter @{ LogName = 'Security'; Id = [int[]]$keyEvents.Keys; StartTime = $start })
        $counts = $records | Group-Object -Property Id -AsHashTable -AsString
        foreach ($id in $keyEvents.Keys) {
            $n = if ($counts -and $counts.ContainsKey([string]$id)) { $counts[[string]$id].Count } else { 0 }
            $status = 'OK'
            if ($id -eq 1102 -and $n -gt 0) { $status = 'Critical' }
            elseif ($id -in 4728, 4732, 4756, 4720 -and $n -gt 0) { $status = 'Warning' }
            elseif ($id -in 4625, 4771) { $status = Get-AcademyThresholdStatus -Value $n -Warning 20 -Critical 200 }
            elseif ($id -eq 4740) { $status = Get-AcademyThresholdStatus -Value $n -Warning 1 -Critical 10 }
            $security.Add([pscustomobject]@{ ComputerName = $computer; EventId = $id; Description = $keyEvents[$id]; Count = $n; Status = $status })
        }

        foreach ($log in 'System', 'Application') {
            $problems = @(Get-FilteredEvent -Computer $computer -Filter @{ LogName = $log; Level = 1, 2, 3; StartTime = $start })
            $problems | Group-Object -Property ProviderName | Sort-Object -Property Count -Descending | Select-Object -First $Top |
                ForEach-Object -Process {
                    $latest = $_.Group | Sort-Object -Property TimeCreated -Descending | Select-Object -First 1
                    $sources.Add([pscustomobject]@{
                            ComputerName  = $computer
                            Log           = $log
                            Provider      = $_.Name
                            Count         = $_.Count
                            Errors        = @($_.Group | Where-Object -FilterScript { $_.Level -le 2 }).Count
                            LatestId      = $latest.Id
                            LatestTime    = $latest.TimeCreated
                            LatestMessage = (([string]$latest.Message) -split "`r?`n")[0]
                        })
                }
        }
    }
    catch {
        Write-Warning -Message "${computer}: $($_.Exception.Message)"
        $security.Add([pscustomobject]@{ ComputerName = $computer; EventId = $null; Description = "Query failed: $($_.Exception.Message)"; Count = $null; Status = 'Critical' })
    }
}

if ($PSCmdlet.ShouldProcess($OutputFolder, 'Write event summary CSV and HTML reports')) {
    try {
        New-Item -Path $OutputFolder -ItemType Directory -Force | Out-Null
        $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
        $security | Export-Csv -Path (Join-Path -Path $OutputFolder -ChildPath "EventSummary-$stamp-security.csv") -NoTypeInformation -Encoding UTF8
        $sources | Export-Csv -Path (Join-Path -Path $OutputFolder -ChildPath "EventSummary-$stamp-sources.csv") -NoTypeInformation -Encoding UTF8
        $html = ConvertTo-AcademyHtmlReport -Title "Event log summary - last $Hours hours" -Section @(
            @{ Heading = 'Key security events'; Data = $security }
            @{ Heading = "Top $Top error/warning sources (System and Application)"; Data = $sources }
        )
        $htmlPath = Join-Path -Path $OutputFolder -ChildPath "EventSummary-$stamp.html"
        Set-Content -Path $htmlPath -Value $html -Encoding UTF8
        Write-Information -MessageData "Report written to $htmlPath" -InformationAction Continue
    }
    catch {
        Write-Error -Message "Could not write reports: $($_.Exception.Message)"
    }
}

$security | Where-Object -FilterScript { $_.Count -gt 0 -or $_.Status -ne 'OK' }
