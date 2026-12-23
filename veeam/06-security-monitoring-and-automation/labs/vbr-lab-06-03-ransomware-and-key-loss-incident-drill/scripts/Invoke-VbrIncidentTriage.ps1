<#
.SYNOPSIS
    Malware incident triage on the backup server: list detection events, show the malware status of every restore
    point of one machine, optionally start an antivirus/YARA scan of its backups, and (with confirmation) mark a
    restore point clean after investigation.

.DESCRIPTION
    Runs on VBR01 (lab 06-03). Credentials come from Get-Credential; nothing is stored.
      -Action Events     malware detection events (Get-VBRMalwareDetectionEvent), optionally for -Machine.
      -Action Points     restore points of -Machine with CreationDate and Status (Clean/Suspicious/Infected),
                         newest first, and the newest point whose status is Clean (the recovery candidate).
      -Action Scan       Start-VBRScanBackup for -Machine with -ScanMode (AllInInterval, FirstInInterval, MostRecent)
                         over -FromTime..-ToTime, antivirus and optionally YARA rule -YaraRule (file name of a rule
                         placed in the YARA rules folder of the backup server). Asynchronous.
      -Action MarkClean  Set-VBRObjectRestorePointStatus -Status Clean for the point with -RestorePointId.
                         High impact: asks for confirmation; only after the investigation is documented.
    Writes a CSV per action to -OutFolder for the incident record.

.EXAMPLE
    .\Invoke-VbrIncidentTriage.ps1 -Action Events
    .\Invoke-VbrIncidentTriage.ps1 -Action Points -Machine APP01
    .\Invoke-VbrIncidentTriage.ps1 -Action Scan -Machine APP01 -ScanMode AllInInterval -FromTime (Get-Date).AddDays(-3) -ToTime (Get-Date)
    .\Invoke-VbrIncidentTriage.ps1 -Action MarkClean -RestorePointId <guid>

.NOTES
    Lab: vbr-lab-06-03-ransomware-and-key-loss-incident-drill. Validation status: static review (not executed).
    Cmdlets and object properties per the v13 PowerShell reference (build 13.2). Start-VBRScanBackup needs the
    Enterprise edition or higher (the free 30-day trial covers it).
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory)]
    [ValidateSet('Events', 'Points', 'Scan', 'MarkClean')]
    [string]$Action,
    [string]$Server = 'localhost',
    [string]$Machine,
    [ValidateSet('AllInInterval', 'FirstInInterval', 'MostRecent')]
    [string]$ScanMode = 'MostRecent',
    [datetime]$FromTime = (Get-Date).AddDays(-7),
    [datetime]$ToTime = (Get-Date),
    [string]$YaraRule,
    [guid]$RestorePointId,
    [string]$OutFolder = 'C:\Drill\06-03'
)

$ErrorActionPreference = 'Stop'
Import-Module Veeam.Backup.PowerShell -ErrorAction Stop
Connect-VBRServer -Server $Server -Credential (Get-Credential -Message "Veeam Backup & Replication on $Server")

function Save-Evidence {
    param([Parameter(Mandatory)][object[]]$InputObject, [Parameter(Mandatory)][string]$Name)
    if (-not (Test-Path $OutFolder)) { New-Item -ItemType Directory -Path $OutFolder | Out-Null }
    $file = Join-Path $OutFolder ('{0}-{1:yyyyMMdd-HHmmss}.csv' -f $Name, (Get-Date))
    $InputObject | Export-Csv -Path $file -NoTypeInformation
    Write-Verbose "Evidence written to $file"
}

try {
    switch ($Action) {
        'Events' {
            $events = if ($Machine) { Get-VBRMalwareDetectionEvent -ObjectName $Machine } else { Get-VBRMalwareDetectionEvent }
            $rows = @($events | Sort-Object DetectionTime -Descending |
                Select-Object DetectionTime, ObjectName, Type, Status, State, CreatedBy, Message)
            if ($rows.Count) { Save-Evidence -InputObject $rows -Name 'malware-events' }
            $rows
        }
        'Points' {
            if (-not $Machine) { throw '-Machine is required' }
            $points = @(Get-VBRObjectRestorePoint -Name $Machine | Sort-Object CreationDate -Descending |
                Select-Object Name, CreationDate, Status, Id, BackupId)
            if ($points.Count) { Save-Evidence -InputObject $points -Name "points-$Machine" }
            $points
            $clean = $points | Where-Object { "$($_.Status)" -eq 'Clean' } | Select-Object -First 1
            if ($clean) { Write-Output "Newest CLEAN point: $($clean.CreationDate) (Id $($clean.Id))" }
            else { Write-Warning 'No restore point with status Clean - scan older points before restoring.' }
        }
        'Scan' {
            if (-not $Machine) { throw '-Machine is required' }
            $objects = @(Get-VBRBackupObject | Where-Object Name -eq $Machine)
            if (-not $objects) { throw "No backup object for '$Machine'" }
            $params = @{
                Object              = $objects
                ScanMode            = $ScanMode
                EnableAntivirusScan = $true
                RunAsync            = $true
            }
            if ($ScanMode -ne 'MostRecent') { $params.FromPointInTime = $FromTime; $params.ToPointInTime = $ToTime }
            if ($YaraRule) { $params.EnableYARAScan = $true; $params.YARARule = $YaraRule }
            if ($PSCmdlet.ShouldProcess($Machine, "Start-VBRScanBackup ($ScanMode)")) {
                Start-VBRScanBackup @params
                Write-Output 'Scan started; follow it in the console (History) and re-run -Action Points afterwards.'
            }
        }
        'MarkClean' {
            if (-not $RestorePointId) { throw '-RestorePointId is required' }
            $rp = Get-VBRObjectRestorePoint -Id $RestorePointId
            if (-not $rp) { throw "Restore point $RestorePointId not found" }
            if ($PSCmdlet.ShouldProcess("$($rp[0].Name) $($rp[0].CreationDate) (status $($rp[0].Status))", 'Mark restore point CLEAN')) {
                Set-VBRObjectRestorePointStatus -RestorePoint $rp[0] -Status Clean
                Get-VBRObjectRestorePoint -Id $RestorePointId | Select-Object Name, CreationDate, Status
            }
        }
    }
}
finally {
    Disconnect-VBRServer
}
