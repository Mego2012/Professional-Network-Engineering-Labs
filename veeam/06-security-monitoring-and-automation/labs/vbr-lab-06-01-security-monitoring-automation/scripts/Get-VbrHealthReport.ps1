<#
.SYNOPSIS
    Builds a daily Veeam health report (job results, repositories, backup server exposure) as HTML.

.DESCRIPTION
    Implements Task 6 of lab vbr-lab-06-01-security-monitoring-automation. Run on MON01 (or any host
    with the Veeam Backup & Replication console installed). Read-only on the backup server.
    Sections:
      - Sessions of the last -Hours hours that did not end with Success.
      - Repositories with their path and type.
      - Backup server exposure: TCP 9392 (console), 9419 (REST API), 3389 (RDP) and 445 (SMB)
        reachability from this host, to compare with the intended firewall policy.
    The report is written to -OutFile. Deliver it with your mail relay or the Veeam ONE report
    scheduler; this script deliberately does not handle SMTP credentials.

.PARAMETER VbrServer
    Backup server (default vbr01.corp.example.com).

.PARAMETER Hours
    Look-back window (default 24).

.PARAMETER OutFile
    HTML output file (default .\vbr-health-<date>.html).

.EXAMPLE
    .\Get-VbrHealthReport.ps1 -Verbose

.NOTES
    Lab: vbr-lab-06-01-security-monitoring-automation. Validation status: static review.
    Veeam PowerShell reference: https://helpcenter.veeam.com/docs/vbr/powershell/
    Cmdlets used: Connect-VBRServer, Get-VBRBackupSession, Get-VBRBackupRepository, Disconnect-VBRServer.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$VbrServer = 'vbr01.corp.example.com',

    [ValidateRange(1, 168)]
    [int]$Hours = 24,

    [string]$OutFile = (Join-Path -Path (Get-Location) -ChildPath ("vbr-health-{0:yyyyMMdd}.html" -f (Get-Date)))
)

$ErrorActionPreference = 'Stop'
Import-Module Veeam.Backup.PowerShell
Connect-VBRServer -Server $VbrServer -Credential (Get-Credential -Message "Veeam account on $VbrServer (Backup Viewer is enough)")
try {
    $since = (Get-Date).AddHours(-$Hours)
    $problems = Get-VBRBackupSession |
        Where-Object { $_.CreationTime -ge $since -and $_.Result -ne 'Success' } |
        Select-Object JobName, Result, CreationTime, EndTime
    $repos = Get-VBRBackupRepository | Select-Object Name, Path, Type
}
finally {
    Disconnect-VBRServer
}

$exposure = foreach ($p in 9392, 9419, 3389, 445) {
    $t = Test-NetConnection -ComputerName $VbrServer -Port $p -WarningAction SilentlyContinue
    [pscustomobject]@{ Port = $p; ReachableFromThisHost = $t.TcpTestSucceeded }
}

$style = '<style>body{font-family:Segoe UI,Arial;font-size:13px} table{border-collapse:collapse} td,th{border:1px solid #999;padding:3px 8px}</style>'
$html = @(
    "<h1>Veeam health report - $VbrServer - $(Get-Date -Format 'yyyy-MM-dd HH:mm')</h1>"
    "<h2>Sessions not Success (last $Hours h): $(@($problems).Count)</h2>"
    ($problems | ConvertTo-Html -Fragment)
    '<h2>Repositories</h2>'
    ($repos | ConvertTo-Html -Fragment)
    '<h2>Backup server exposure from this host</h2>'
    ($exposure | ConvertTo-Html -Fragment)
)

if ($PSCmdlet.ShouldProcess($OutFile, 'Write HTML report')) {
    ConvertTo-Html -Head $style -Body ($html -join "`n") -Title 'Veeam health report' | Set-Content -Path $OutFile -Encoding utf8
    Write-Verbose "Report written to $OutFile"
}
[pscustomobject]@{ Report = $OutFile; ProblemSessions = @($problems).Count; Repositories = @($repos).Count }
