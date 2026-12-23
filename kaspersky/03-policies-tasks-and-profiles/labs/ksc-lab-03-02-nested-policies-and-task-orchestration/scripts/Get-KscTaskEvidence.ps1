<#
.SYNOPSIS
    Client-side evidence for Kaspersky Security Center task and Network Agent policy results:
    synchronization interval applied by the Network Agent policy, installation result of an
    application deployed by an "Install application remotely" task, Windows Installer events
    and pending reboot state.

.DESCRIPTION
    Read-only. Run elevated on a managed client after the tasks of ksc-lab-03-02 have run.
      * klnagchk: server address and "Synchronization interval (min)" - shows whether the
        Network Agent policy of the device's group reached the agent.
      * Uninstall registry keys (64- and 32-bit) matching -ApplicationName - shows whether the
        remotely installed package is present and its version.
      * MsiInstaller events 1033 (product installed, with exit status) and 11707/11708
        (installation completed successfully / failed) from the Application log since -Since.
      * Pending reboot flags (Component Based Servicing, Windows Update, PendingFileRenameOperations)
        - KSC installation tasks can be configured to restart or to wait for a restart.
    The KSC task results remain the authority; this script explains the device's side.

.PARAMETER ApplicationName
    Wildcard for the DisplayName of the deployed application.

.PARAMETER Since
    Start time for the event search.

.EXAMPLE
    .\Get-KscTaskEvidence.ps1 -ApplicationName '7-Zip*' | Format-List

.NOTES
    Lab: ksc-lab-03-02-nested-policies-and-task-orchestration. Validation status: static review.
#>
[CmdletBinding()]
param(
    [string]$ApplicationName = '7-Zip*',
    [datetime]$Since = (Get-Date).AddDays(-1),
    [string]$KlnagchkPath = (Join-Path -Path ${env:ProgramFiles(x86)} -ChildPath 'Kaspersky Lab\NetworkAgent\klnagchk.exe')
)

$ErrorActionPreference = 'Stop'

# Network Agent settings received from the policy
$syncInterval = $null
$server = $null
if (Test-Path -LiteralPath $KlnagchkPath -PathType Leaf) {
    $raw = (& $KlnagchkPath 2>&1 | ForEach-Object { $_.ToString() }) -join [Environment]::NewLine
    $m = [regex]::Match($raw, 'Synchronization interval \(min\):\s*(\d+)', 'IgnoreCase')
    if ($m.Success) { $syncInterval = [int]$m.Groups[1].Value }
    $m = [regex]::Match($raw, "Administration Server address:\s*'?([^'\r\n]+)'?", 'IgnoreCase')
    if ($m.Success) { $server = $m.Groups[1].Value.Trim() }
}

# Installed application
$keys = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
$apps = Get-ItemProperty -Path $keys -ErrorAction SilentlyContinue |
    Where-Object { $_.PSObject.Properties['DisplayName'] -and $_.DisplayName -like $ApplicationName } |
    ForEach-Object { '{0} {1} (installed {2})' -f $_.DisplayName, $_.DisplayVersion, $_.InstallDate }

# Windows Installer events
$msi = Get-WinEvent -FilterHashtable @{ LogName = 'Application'; ProviderName = 'MsiInstaller'; Id = 1033, 11707, 11708; StartTime = $Since } -ErrorAction SilentlyContinue |
    Select-Object -First 10 |
    ForEach-Object { '{0:yyyy-MM-dd HH:mm} [{1}] {2}' -f $_.TimeCreated, $_.Id, ($_.Message -split "`r?`n")[0] }

# Pending reboot
$pending = @()
if (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending') { $pending += 'CBS' }
if (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired') { $pending += 'WindowsUpdate' }
$pfro = Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager' -Name PendingFileRenameOperations -ErrorAction SilentlyContinue
if ($pfro) { $pending += 'PendingFileRename' }

[pscustomobject]@{
    ComputerName           = $env:COMPUTERNAME
    AgentServer            = $server
    SyncIntervalMinutes    = $syncInterval
    InstalledApplication   = if ($apps) { $apps -join '; ' } else { 'not installed' }
    MsiEvents              = $msi -join [Environment]::NewLine
    PendingReboot          = if ($pending) { $pending -join ', ' } else { 'none' }
}
