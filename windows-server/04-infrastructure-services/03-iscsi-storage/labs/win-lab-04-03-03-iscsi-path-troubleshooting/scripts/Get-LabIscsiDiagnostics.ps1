#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Collects iSCSI, MPIO, firewall and event-log evidence on a target or initiator (read-only).

.DESCRIPTION
    Detects whether the local server is an iSCSI target (IscsiTarget module + role installed) or an
    initiator, and collects:
      Target    - listener portals, targets with ACL/LUN mappings/status, virtual disks, block firewall rules
      Initiator - initiator IQN, portals, targets, sessions and connections, MPIO disks and policy,
                  TCP 3260 reachability of every portal, iScsiPrt and mpio events from the last -Hours
    Nothing is changed. With -ReportPath the output is also written to a text file (the only write,
    guarded by ShouldProcess).

.PARAMETER Hours
    Event-log window. Default 2.

.PARAMETER ReportPath
    Optional file for the report, for example C:\Reports\iscsi-SRV-CLN02.txt.

.EXAMPLE
    .\Get-LabIscsiDiagnostics.ps1 -Hours 1 -ReportPath C:\Reports\iscsi.txt -WhatIf

.NOTES
    Lab: win-lab-04-03-03-iscsi-path-troubleshooting. Static review only - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateRange(1, 168)][int]$Hours = 2,
    [ValidatePattern('^[A-Za-z]:\\.+')][string]$ReportPath
)

$ErrorActionPreference = 'Continue'
$since = (Get-Date).AddHours(-$Hours)
$isTarget = (Get-WindowsFeature -Name FS-iSCSITarget-Server -ErrorAction SilentlyContinue).Installed

$report = & {
    "=== $env:COMPUTERNAME  $(Get-Date -Format s)  role: $(if ($isTarget) { 'TARGET' } else { 'INITIATOR' }) ==="
    if ($isTarget) {
        '--- Listener portals'
        Get-IscsiTargetServerSetting | Select-Object -ExpandProperty Portals | Format-Table -AutoSize | Out-String
        '--- Targets'
        Get-IscsiServerTarget | Format-List TargetName, Status, InitiatorIds, LunMappings, EnableChap | Out-String
        '--- Virtual disks'
        Get-IscsiVirtualDisk | Format-Table Path, Status, Size, Enabled -AutoSize | Out-String
        '--- Enabled inbound BLOCK rules for TCP 3260'
        Get-NetFirewallRule -Direction Inbound -Action Block -Enabled True -ErrorAction SilentlyContinue |
            Where-Object { ($_ | Get-NetFirewallPortFilter).LocalPort -contains '3260' } |
            ForEach-Object {
                [pscustomobject]@{ Rule = $_.DisplayName; LocalAddress = ($_ | Get-NetFirewallAddressFilter).LocalAddress -join ',' }
            } | Format-Table -AutoSize | Out-String
    }
    else {
        "Initiator IQN: $((Get-InitiatorPort).NodeAddress -join ', ')"
        '--- Portals and reachability'
        foreach ($p in Get-IscsiTargetPortal -ErrorAction SilentlyContinue) {
            $ok = Test-NetConnection -ComputerName $p.TargetPortalAddress -Port 3260 -InformationLevel Quiet -WarningAction SilentlyContinue
            "{0,-15} via {1,-15} TCP3260={2}" -f $p.TargetPortalAddress, $p.InitiatorPortalAddress, $ok
        }
        '--- Discovered targets'
        Get-IscsiTarget -ErrorAction SilentlyContinue | Format-Table NodeAddress, IsConnected -AutoSize | Out-String
        '--- Sessions / connections'
        Get-IscsiSession -ErrorAction SilentlyContinue |
            Format-Table InitiatorPortalAddress, TargetNodeAddress, IsConnected, IsPersistent, AuthenticationType -AutoSize | Out-String
        Get-IscsiConnection -ErrorAction SilentlyContinue | Format-Table InitiatorAddress, TargetAddress -AutoSize | Out-String
        '--- MPIO'
        "Automatic claim: $((Get-MSDSMAutomaticClaimSettings).GetEnumerator() | Out-String)"
        "Global default policy: $(Get-MSDSMGlobalDefaultLoadBalancePolicy)"
        (& mpclaim.exe -s -d) -join [Environment]::NewLine
        '--- iSCSI disks'
        Get-Disk | Where-Object BusType -eq iSCSI | Format-Table Number, FriendlyName, Size, OperationalStatus -AutoSize | Out-String
        "--- iScsiPrt / mpio events since $since"
        Get-WinEvent -FilterHashtable @{ LogName = 'System'; ProviderName = 'iScsiPrt', 'mpio'; StartTime = $since } -ErrorAction SilentlyContinue |
            Select-Object -First 40 TimeCreated, ProviderName, Id, LevelDisplayName, Message | Format-Table -Wrap | Out-String
    }
}

$report
if ($ReportPath -and $PSCmdlet.ShouldProcess($ReportPath, 'Write diagnostics report')) {
    $dir = Split-Path -Path $ReportPath -Parent
    if (-not (Test-Path $dir)) { New-Item -Path $dir -ItemType Directory | Out-Null }
    $report | Out-File -FilePath $ReportPath -Encoding utf8
}
