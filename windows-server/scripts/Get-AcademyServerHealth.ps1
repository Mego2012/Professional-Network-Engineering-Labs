<#
.SYNOPSIS
    Collects server health (CPU, memory, disks, services, uptime, pending reboot, recent errors)
    and writes HTML and CSV reports.

.DESCRIPTION
    For each computer the script opens a CIM session (WSMan) and gathers:
      - average CPU load (Win32_Processor.LoadPercentage),
      - memory used percent (Win32_OperatingSystem),
      - fixed disks with free percent (Win32_LogicalDisk DriveType=3),
      - automatic services that are not running (excluding trigger-start/delayed noise list),
      - uptime from LastBootUpTime,
      - pending reboot (Test-AcademyPendingReboot sent through Invoke-Command),
      - count of Critical/Error events in the System log over the last N hours.
    Each metric is rated OK / Warning / Critical. Results are written to
    <OutputFolder>\ServerHealth-<timestamp>.html, -summary.csv and -disks.csv.
    Unreachable computers are reported with Status Unreachable instead of stopping the run.

.PARAMETER ComputerName
    One or more computers. Accepts a list, for example (Get-Content .\sample-data\servers.txt).

.PARAMETER Credential
    Optional alternate credentials (Get-Credential).

.PARAMETER CpuWarning
    CPU percent warning threshold (critical = CpuWarning + 15, max 100).

.PARAMETER MemoryWarning
    Memory used percent warning threshold (critical = MemoryWarning + 10, max 100).

.PARAMETER DiskFreeWarning
    Disk free percent warning threshold (critical = half of it).

.PARAMETER EventHours
    Look-back window for System log errors (1-168 hours).

.PARAMETER OutputFolder
    Report folder. Default: reports next to the script.

.PARAMETER PassThru
    Also return the summary objects (used by New-AcademyInfrastructureReport.ps1).

.EXAMPLE
    .\Get-AcademyServerHealth.ps1 -ComputerName DC01, DC02, SRV01 -WhatIf

.EXAMPLE
    .\Get-AcademyServerHealth.ps1 -ComputerName (Get-Content .\sample-data\servers.txt) -OutputFolder C:\Reports -PassThru

.NOTES
    Requires WinRM to the targets and local administrator rights (or Remote Management Users
    plus Event Log Readers). Read-only on the targets; -WhatIf skips writing report files.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [ValidatePattern('^[A-Za-z0-9.-]{1,253}$')]
    [string[]]$ComputerName = @($env:COMPUTERNAME),

    [Parameter()]
    [System.Management.Automation.PSCredential]
    [System.Management.Automation.Credential()]
    $Credential = [System.Management.Automation.PSCredential]::Empty,

    [Parameter()]
    [ValidateRange(1, 99)]
    [int]$CpuWarning = 80,

    [Parameter()]
    [ValidateRange(1, 99)]
    [int]$MemoryWarning = 85,

    [Parameter()]
    [ValidateRange(2, 90)]
    [int]$DiskFreeWarning = 20,

    [Parameter()]
    [ValidateRange(1, 168)]
    [int]$EventHours = 24,

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$OutputFolder = (Join-Path -Path $PSScriptRoot -ChildPath 'reports'),

    [Parameter()]
    [switch]$PassThru
)

Import-Module -Name (Join-Path -Path $PSScriptRoot -ChildPath 'AcademyCommon.psm1') -Force -ErrorAction Stop

$cpuCritical = [math]::Min(100, $CpuWarning + 15)
$memCritical = [math]::Min(100, $MemoryWarning + 10)
$diskCritical = [math]::Floor($DiskFreeWarning / 2)
# Automatic services that commonly stop by design (trigger start / delayed start).
$ignoredServices = @('gupdate', 'sppsvc', 'RemoteRegistry', 'MapsBroker', 'edgeupdate', 'tiledatamodelsvc', 'WbioSrvc', 'CDPSvc', 'ShellHWDetection')

$remoteParams = @{}
if ($Credential -ne [System.Management.Automation.PSCredential]::Empty) { $remoteParams.Credential = $Credential }

$summary = [System.Collections.Generic.List[object]]::new()
$disks = [System.Collections.Generic.List[object]]::new()

foreach ($computer in $ComputerName) {
    Write-Verbose -Message "Collecting $computer"
    $cim = $null
    try {
        $cim = New-CimSession -ComputerName $computer -ErrorAction Stop @remoteParams
        $os = Get-CimInstance -CimSession $cim -ClassName Win32_OperatingSystem -ErrorAction Stop
        $cpu = (Get-CimInstance -CimSession $cim -ClassName Win32_Processor -ErrorAction Stop | Measure-Object -Property LoadPercentage -Average).Average
        $memUsed = [math]::Round(100 - ($os.FreePhysicalMemory / $os.TotalVisibleMemorySize * 100), 1)
        $uptime = (Get-Date) - $os.LastBootUpTime

        $stopped = @(Get-CimInstance -CimSession $cim -ClassName Win32_Service -Filter "StartMode='Auto' AND State<>'Running'" -ErrorAction Stop |
                Where-Object -FilterScript { $ignoredServices -notcontains $_.Name })

        $worstDisk = 'OK'
        foreach ($d in Get-CimInstance -CimSession $cim -ClassName Win32_LogicalDisk -Filter 'DriveType=3' -ErrorAction Stop) {
            if (-not $d.Size) { continue }
            $freePct = [math]::Round($d.FreeSpace / $d.Size * 100, 1)
            $diskStatus = Get-AcademyThresholdStatus -Value $freePct -Warning $DiskFreeWarning -Critical $diskCritical -LowerIsWorse
            if ($diskStatus -eq 'Critical' -or ($diskStatus -eq 'Warning' -and $worstDisk -eq 'OK')) { $worstDisk = $diskStatus }
            $disks.Add([pscustomobject]@{
                    ComputerName = $computer
                    Drive        = $d.DeviceID
                    SizeGB       = [math]::Round($d.Size / 1GB, 1)
                    FreeGB       = [math]::Round($d.FreeSpace / 1GB, 1)
                    FreePercent  = $freePct
                    Status       = $diskStatus
                })
        }

        $pendingReboot = Invoke-Command -ComputerName $computer -ScriptBlock ${function:Test-AcademyPendingReboot} -ErrorAction Stop @remoteParams

        $errorCount = 0
        try {
            $filter = @{ LogName = 'System'; Level = 1, 2; StartTime = (Get-Date).AddHours(-$EventHours) }
            $eventParams = @{ ComputerName = $computer; FilterHashtable = $filter; ErrorAction = 'Stop' }
            if ($remoteParams.Credential) { $eventParams.Credential = $remoteParams.Credential }
            $errorCount = @(Get-WinEvent @eventParams).Count
        }
        catch {
            if ($_.FullyQualifiedErrorId -notmatch 'NoMatchingEventsFound') { throw }
        }

        $cpuStatus = Get-AcademyThresholdStatus -Value $cpu -Warning $CpuWarning -Critical $cpuCritical
        $memStatus = Get-AcademyThresholdStatus -Value $memUsed -Warning $MemoryWarning -Critical $memCritical
        $svcStatus = if ($stopped.Count -gt 0) { 'Warning' } else { 'OK' }
        $evtStatus = Get-AcademyThresholdStatus -Value $errorCount -Warning 1 -Critical 20
        $rebootStatus = if ($pendingReboot) { 'Warning' } else { 'OK' }
        $all = @($cpuStatus, $memStatus, $worstDisk, $svcStatus, $evtStatus, $rebootStatus)
        $overall = if ($all -contains 'Critical') { 'Critical' } elseif ($all -contains 'Warning') { 'Warning' } else { 'OK' }

        $summary.Add([pscustomobject]@{
                ComputerName    = $computer
                Status          = $overall
                OS              = $os.Caption
                UptimeDays      = [math]::Round($uptime.TotalDays, 1)
                CpuPercent      = [math]::Round($cpu, 0)
                CpuStatus       = $cpuStatus
                MemoryPercent   = $memUsed
                MemoryStatus    = $memStatus
                DiskStatus      = $worstDisk
                StoppedServices = (($stopped | ForEach-Object -Process { $_.Name }) -join ';')
                ServiceStatus   = $svcStatus
                PendingReboot   = [bool]$pendingReboot
                SystemErrors    = $errorCount
                EventStatus     = $evtStatus
            })
    }
    catch {
        Write-Warning -Message "${computer}: $($_.Exception.Message)"
        $summary.Add([pscustomobject]@{
                ComputerName = $computer; Status = 'Critical'; OS = 'Unreachable'; UptimeDays = $null; CpuPercent = $null; CpuStatus = $null
                MemoryPercent = $null; MemoryStatus = $null; DiskStatus = $null; StoppedServices = $_.Exception.Message
                ServiceStatus = $null; PendingReboot = $null; SystemErrors = $null; EventStatus = $null
            })
    }
    finally {
        if ($cim) { Remove-CimSession -CimSession $cim }
    }
}

$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$htmlPath = Join-Path -Path $OutputFolder -ChildPath "ServerHealth-$stamp.html"
if ($PSCmdlet.ShouldProcess($OutputFolder, 'Write HTML and CSV health reports')) {
    try {
        New-Item -Path $OutputFolder -ItemType Directory -Force | Out-Null
        $summary | Export-Csv -Path (Join-Path -Path $OutputFolder -ChildPath "ServerHealth-$stamp-summary.csv") -NoTypeInformation -Encoding UTF8
        $disks | Export-Csv -Path (Join-Path -Path $OutputFolder -ChildPath "ServerHealth-$stamp-disks.csv") -NoTypeInformation -Encoding UTF8
        $html = ConvertTo-AcademyHtmlReport -Title 'Academy server health report' -Section @(
            @{ Heading = 'Summary'; Data = $summary }
            @{ Heading = 'Fixed disks'; Data = $disks }
        )
        Set-Content -Path $htmlPath -Value $html -Encoding UTF8
        Write-Information -MessageData "Report written to $htmlPath" -InformationAction Continue
    }
    catch {
        Write-Error -Message "Could not write reports: $($_.Exception.Message)"
    }
}

if ($PassThru) { $summary } else { $summary | Select-Object -Property ComputerName, Status, CpuPercent, MemoryPercent, DiskStatus, PendingReboot, SystemErrors }
