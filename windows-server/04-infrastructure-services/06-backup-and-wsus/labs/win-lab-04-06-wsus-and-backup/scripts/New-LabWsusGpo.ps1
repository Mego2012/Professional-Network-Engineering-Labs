#Requires -Version 5.1
#Requires -Modules GroupPolicy
<#
.SYNOPSIS
    Creates and links the WSUS client GPOs for lab win-lab-04-06-wsus-and-backup.

.DESCRIPTION
    WSUS-Servers      : intranet update service, client-side target group, AUOptions 3
                        (download and notify), no Internet Windows Update locations.
    WSUS-Workstations : same service, target group Workstations, AUOptions 4 with a daily
                        03:00 install schedule.
    Values are written as registry-based policy with Set-GPRegistryValue.

.PARAMETER WsusUrl
    URL of the WSUS server including port (8530 HTTP or 8531 HTTPS).

.PARAMETER ServerOU
    DN of the servers OU.

.PARAMETER WorkstationOU
    DN of the workstations OU.

.PARAMETER ServerTargetGroup
    WSUS group name for servers. Default Servers-Pilot.

.EXAMPLE
    .\New-LabWsusGpo.ps1 -WsusUrl 'http://srv-wsus01.corp.example.com:8530' -ServerOU 'OU=Servers,DC=corp,DC=example,DC=com' -WorkstationOU 'OU=Workstations,DC=corp,DC=example,DC=com' -WhatIf

.NOTES
    Lab: win-lab-04-06-wsus-and-backup. Static review only.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][ValidatePattern('^https?://[A-Za-z0-9.-]+:(8530|8531)$')][string]$WsusUrl,
    [Parameter(Mandatory)][ValidatePattern('^OU=.+,DC=.+$')][string]$ServerOU,
    [Parameter(Mandatory)][ValidatePattern('^OU=.+,DC=.+$')][string]$WorkstationOU,
    [ValidateNotNullOrEmpty()][string]$ServerTargetGroup = 'Servers-Pilot'
)

$ErrorActionPreference = 'Stop'
$wu = 'HKLM\Software\Policies\Microsoft\Windows\WindowsUpdate'
$au = "$wu\AU"

$plan = @(
    @{ Name = 'WSUS-Servers'; Target = $ServerOU; Group = $ServerTargetGroup; AUOptions = 3 },
    @{ Name = 'WSUS-Workstations'; Target = $WorkstationOU; Group = 'Workstations'; AUOptions = 4 }
)

foreach ($p in $plan) {
    if (-not (Get-GPO -Name $p.Name -ErrorAction SilentlyContinue) -and $PSCmdlet.ShouldProcess($p.Name, 'Create GPO')) {
        New-GPO -Name $p.Name -Comment 'Lab 04-06 WSUS client settings' | Out-Null
    }
    if ($PSCmdlet.ShouldProcess($p.Name, "Set WUServer=$WsusUrl, TargetGroup=$($p.Group), AUOptions=$($p.AUOptions)")) {
        $values = @(
            @{ Key = $wu; ValueName = 'WUServer'; Type = 'String'; Value = $WsusUrl },
            @{ Key = $wu; ValueName = 'WUStatusServer'; Type = 'String'; Value = $WsusUrl },
            @{ Key = $wu; ValueName = 'TargetGroupEnabled'; Type = 'DWord'; Value = 1 },
            @{ Key = $wu; ValueName = 'TargetGroup'; Type = 'String'; Value = $p.Group },
            @{ Key = $wu; ValueName = 'DoNotConnectToWindowsUpdateInternetLocations'; Type = 'DWord'; Value = 1 },
            @{ Key = $au; ValueName = 'UseWUServer'; Type = 'DWord'; Value = 1 },
            @{ Key = $au; ValueName = 'NoAutoUpdate'; Type = 'DWord'; Value = 0 },
            @{ Key = $au; ValueName = 'AUOptions'; Type = 'DWord'; Value = $p.AUOptions },
            @{ Key = $au; ValueName = 'DetectionFrequencyEnabled'; Type = 'DWord'; Value = 1 },
            @{ Key = $au; ValueName = 'DetectionFrequency'; Type = 'DWord'; Value = 4 }
        )
        if ($p.AUOptions -eq 4) {
            $values += @{ Key = $au; ValueName = 'ScheduledInstallDay'; Type = 'DWord'; Value = 0 }
            $values += @{ Key = $au; ValueName = 'ScheduledInstallTime'; Type = 'DWord'; Value = 3 }
        }
        foreach ($v in $values) {
            Set-GPRegistryValue -Name $p.Name -Key $v.Key -ValueName $v.ValueName -Type $v.Type -Value $v.Value | Out-Null
        }
    }
    $linked = (Get-GPInheritance -Target $p.Target).GpoLinks | Where-Object DisplayName -eq $p.Name
    if (-not $linked -and $PSCmdlet.ShouldProcess($p.Target, "Link $($p.Name)")) {
        New-GPLink -Name $p.Name -Target $p.Target -LinkEnabled Yes | Out-Null
    }
}

foreach ($p in $plan) {
    Get-GPRegistryValue -Name $p.Name -Key $wu -ErrorAction SilentlyContinue |
        Select-Object @{ n = 'GPO'; e = { $p.Name } }, ValueName, Value | Format-Table -AutoSize
}
