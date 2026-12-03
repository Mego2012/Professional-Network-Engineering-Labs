<#
.SYNOPSIS
    Checks whether a Windows guest or agent-protected server is ready for application-aware backup.

.DESCRIPTION
    Used in lab vbr-lab-03-01-hyperv-and-agent-backup (Tasks 2 and 6) and ticket TS-VBR-002.
    Run INSIDE the protected Windows machine (APP01, FS01 or SRV-PHY01). Read-only checks:
      - Volume Shadow Copy (VSS) and related services can start.
      - Every VSS writer reports state 'Stable' and 'No error' (parses 'vssadmin list writers').
      - The guest processing account (or a group that contains it) is a direct member of the
        local Administrators group. Nested group membership is not expanded.
      - Free space for shadow copies on each fixed volume (warns below the threshold).
      - Inbound SMB (TCP 445) firewall rule enabled for runtime process deployment.

.PARAMETER GuestAccount
    Account(s) or group(s) that grant Veeam guest processing rights; the check passes if any of
    them is a direct member of local Administrators (default CORP\svc-vbr-guest, CORP\GG-VBR-GuestAdmins).

.PARAMETER MinFreePercent
    Warn if a volume has less free space than this percentage (default 10).

.EXAMPLE
    .\Test-GuestVssReadiness.ps1 | Format-Table -AutoSize

.NOTES
    Lab: vbr-lab-03-01-hyperv-and-agent-backup. Validation status: static review.
    Veeam PowerShell reference: https://helpcenter.veeam.com/docs/vbr/powershell/
    This script uses only Windows cmdlets and vssadmin; no Veeam module is required in the guest.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string[]]$GuestAccount = @('CORP\svc-vbr-guest', 'CORP\GG-VBR-GuestAdmins'),

    [ValidateRange(1, 50)]
    [int]$MinFreePercent = 10
)

#Requires -RunAsAdministrator
$ErrorActionPreference = 'Stop'
$out = [System.Collections.Generic.List[object]]::new()

function Add-Check {
    param([string]$Check, [string]$Item, [bool]$Ok, [string]$Detail)
    $out.Add([pscustomobject]@{ Check = $Check; Item = $Item; OK = $Ok; Detail = $Detail })
}

# Services: VSS is Manual start by default, so 'Stopped' is fine as long as it is not Disabled.
foreach ($name in 'VSS', 'swprv') {
    $svc = Get-Service -Name $name
    Add-Check 'Service' $name ($svc.StartType -ne 'Disabled') "$($svc.Status) / $($svc.StartType)"
}

# VSS writers
$raw = vssadmin list writers
$writer = $null
foreach ($line in $raw) {
    if ($line -match "Writer name:\s+'(.+)'") { $writer = $Matches[1] }
    elseif ($line -match 'State:\s+\[\d+\]\s+(.+)$') { $state = $Matches[1].Trim() }
    elseif ($line -match 'Last error:\s+(.+)$' -and $writer) {
        $err = $Matches[1].Trim()
        Add-Check 'VSS writer' $writer ($state -eq 'Stable' -and $err -eq 'No error') "$state / $err"
        $writer = $null
    }
}

# Local Administrators membership of the guest processing account
$admins = Get-LocalGroupMember -Group 'Administrators' | Select-Object -ExpandProperty Name
$hit = @($GuestAccount | Where-Object { $admins -contains $_ })
Add-Check 'Local admin' ($GuestAccount -join ' | ') ($hit.Count -gt 0) ($admins -join '; ')

# Free space per fixed volume
foreach ($v in Get-Volume | Where-Object { $_.DriveType -eq 'Fixed' -and $_.DriveLetter }) {
    $pct = if ($v.Size) { [math]::Round(100 * $v.SizeRemaining / $v.Size, 1) } else { 0 }
    Add-Check 'Free space' "$($v.DriveLetter):" ($pct -ge $MinFreePercent) "$pct % free"
}

# SMB inbound (runtime process deployment over ADMIN$)
$smb = Get-NetFirewallRule -Name 'FPS-SMB-In-TCP' -ErrorAction SilentlyContinue
Add-Check 'Firewall' 'FPS-SMB-In-TCP' ([bool]($smb -and $smb.Enabled -eq 'True')) "$($smb.Enabled)"

$out
