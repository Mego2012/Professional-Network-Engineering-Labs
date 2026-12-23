<#
.SYNOPSIS
    Records the timeline of a backup-server loss drill and measures RTO, configuration RPO and recovery evidence.

.DESCRIPTION
    Runs on ADM01 (lab 01-04). State is kept in a CLIXML file (works in Windows PowerShell 5.1 and PowerShell 7) (default C:\Drill\drill.xml).
      -Phase Baseline   connects to the backup server and saves job names, repository names, restore point
                        counts per machine and the newest configuration backup file in -ConfigBackupPath.
      -Phase T0         records the moment the backup server is destroyed.
      -Phase Checkpoint records a named checkpoint (-Name Deployed, Restored, InfraOnline ...).
      -Phase Verify     connects again and compares with the baseline; outputs one result row per criterion.
    Only Get-* cmdlets are used against Veeam; the script changes nothing except its own state file.

.EXAMPLE
    .\Measure-BackupServerRecovery.ps1 -Phase Baseline
    .\Measure-BackupServerRecovery.ps1 -Phase T0
    .\Measure-BackupServerRecovery.ps1 -Phase Checkpoint -Name Deployed
    .\Measure-BackupServerRecovery.ps1 -Phase Verify | Format-Table -AutoSize

.NOTES
    Lab: vbr-lab-01-04-backup-server-loss-drill. Validation status: static review (not executed).
    Cmdlets: Connect-VBRServer, Get-VBRJob, Get-VBRBackupRepository, Get-VBRRestorePoint,
    Get-VBRBackupSession, Disconnect-VBRServer.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateSet('Baseline', 'T0', 'Checkpoint', 'Verify')]
    [string]$Phase,
    [string]$Name,
    [string]$BackupServer = 'vsa01.corp.example.com',
    [string]$ConfigBackupPath = 'D:\VeeamConfig',
    [string]$StateFile = 'C:\Drill\drill.xml',
    [ValidateRange(1, 1440)]
    [int]$RtoMinutes = 90,
    [ValidateRange(1, 168)]
    [int]$ConfigRpoHours = 24
)

$ErrorActionPreference = 'Stop'

function New-Result {
    param([string]$Check, [string]$Target, [bool]$Passed, [string]$Detail)
    [pscustomobject]@{ Check = $Check; Target = $Target; Passed = $Passed; Detail = $Detail }
}

function Get-State {
    if (Test-Path $StateFile) {
        Import-Clixml -Path $StateFile
    }
    else {
        @{ Checkpoints = @{} }
    }
}

function Save-State {
    param([hashtable]$State)
    $dir = Split-Path $StateFile -Parent
    if ($PSCmdlet.ShouldProcess($StateFile, 'Write drill state')) {
        if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }
        $State | Export-Clixml -Path $StateFile
    }
}

function Get-Inventory {
    Import-Module Veeam.Backup.PowerShell
    Connect-VBRServer -Server $BackupServer -Credential (Get-Credential -Message "Backup server account on $BackupServer")
    try {
        $points = @{}
        Get-VBRRestorePoint | Group-Object Name | ForEach-Object { $points[$_.Name] = $_.Count }
        @{
            Jobs          = @(Get-VBRJob | Select-Object -ExpandProperty Name)
            Repositories  = @(Get-VBRBackupRepository | Select-Object -ExpandProperty Name)
            RestorePoints = $points
            Sessions      = @(Get-VBRBackupSession | Sort-Object CreationTime -Descending |
                    Select-Object -First 20 | ForEach-Object {
                        @{ Job = $_.JobName; Result = [string]$_.Result; Time = $_.CreationTime.ToString('o') }
                    })
        }
    }
    finally {
        Disconnect-VBRServer
    }
}

$state = Get-State
switch ($Phase) {
    'Baseline' {
        $state.Baseline = Get-Inventory
        $bco = Get-ChildItem -Path $ConfigBackupPath -Filter *.bco -Recurse -ErrorAction SilentlyContinue |
            Sort-Object LastWriteTime -Descending | Select-Object -First 1
        $state.ConfigBackupTime = if ($bco) { $bco.LastWriteTime.ToString('o') } else { $null }
        Save-State $state
        Write-Output ("Baseline saved: {0} job(s), {1} repositories, newest .bco {2}" -f
            $state.Baseline.Jobs.Count, $state.Baseline.Repositories.Count, $state.ConfigBackupTime)
    }
    'T0' {
        $state.T0 = (Get-Date).ToString('o')
        Save-State $state
        Write-Output "T0 recorded: $($state.T0)"
    }
    'Checkpoint' {
        if (-not $Name) { throw 'Use -Name with -Phase Checkpoint (for example Deployed, Restored, InfraOnline).' }
        $state.Checkpoints[$Name] = (Get-Date).ToString('o')
        Save-State $state
        Write-Output "Checkpoint $Name recorded: $($state.Checkpoints[$Name])"
    }
    'Verify' {
        if (-not $state.T0 -or -not $state.Baseline) { throw 'Run -Phase Baseline and -Phase T0 first.' }
        $t0 = [datetime]$state.T0
        $online = $state.Checkpoints['InfraOnline']
        if ($online) {
            $rto = ([datetime]$online - $t0).TotalMinutes
            New-Result 'RTO' "<= $RtoMinutes min" ($rto -le $RtoMinutes) ("T0 {0:HH:mm:ss} -> InfraOnline {1:HH:mm:ss} = {2:N1} min" -f $t0, [datetime]$online, $rto)
        }
        else {
            New-Result 'RTO' "<= $RtoMinutes min" $false 'checkpoint InfraOnline missing'
        }
        $timeline = ($state.Checkpoints.GetEnumerator() | Sort-Object Value |
                ForEach-Object { '{0} {1:HH:mm:ss}' -f $_.Key, [datetime]$_.Value }) -join '; '
        New-Result 'Checkpoints' 'timeline' ([bool]$timeline) $timeline

        if ($state.ConfigBackupTime) {
            $rpo = ($t0 - [datetime]$state.ConfigBackupTime).TotalHours
            New-Result 'Config RPO' "<= $ConfigRpoHours h" ($rpo -le $ConfigRpoHours) ("backup {0:yyyy-MM-dd HH:mm} -> T0 = {1:N1} h" -f [datetime]$state.ConfigBackupTime, $rpo)
        }
        else {
            New-Result 'Config RPO' "<= $ConfigRpoHours h" $false "no .bco found in $ConfigBackupPath at baseline"
        }

        $now = Get-Inventory
        $jobsOk = @($state.Baseline.Jobs | Where-Object { $now.Jobs -contains $_ })
        New-Result 'Jobs' "baseline $($state.Baseline.Jobs.Count)" ($jobsOk.Count -eq $state.Baseline.Jobs.Count) ("{0} of {1} present" -f $jobsOk.Count, $state.Baseline.Jobs.Count)
        $repoOk = @($state.Baseline.Repositories | Where-Object { $now.Repositories -contains $_ })
        New-Result 'Repositories' "baseline $($state.Baseline.Repositories.Count)" ($repoOk.Count -eq $state.Baseline.Repositories.Count) ("{0} of {1} present" -f $repoOk.Count, $state.Baseline.Repositories.Count)
        foreach ($vm in $state.Baseline.RestorePoints.Keys) {
            $before = [int]$state.Baseline.RestorePoints[$vm]
            $after = if ($now.RestorePoints.ContainsKey($vm)) { [int]$now.RestorePoints[$vm] } else { 0 }
            New-Result 'Restore points' $vm ($after -ge $before) ("baseline $before, now $after")
        }
        $first = $now.Sessions | Where-Object { [datetime]$_.Time -gt $t0 } |
            Sort-Object { [datetime]$_.Time } | Select-Object -First 1
        if ($first) {
            New-Result 'First job after recovery' $first.Job ($first.Result -eq 'Success') ("{0} {1:yyyy-MM-dd HH:mm}" -f $first.Result, [datetime]$first.Time)
        }
        else {
            New-Result 'First job after recovery' '-' $false 'no session after T0'
        }
    }
}
