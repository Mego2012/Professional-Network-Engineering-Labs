#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Injects the troubleshooting faults of lab win-lab-04-03-03-iscsi-path-troubleshooting.

.DESCRIPTION
    Run by the instructor (or by the learner without reading the code) AFTER taking the checkpoint
    'Multipath-OK' of SRV-ISCSI01, SRV-CLN01 and SRV-CLN02.
    Target-side faults (run on SRV-ISCSI01):
      IqnAcl        - replaces the SRV-CLN02 IQN in the access list of cluster-target with a mistyped IQN
      ListenerPathA - disables the iSCSI listener on the path A address
      FirewallPathB - adds an inbound block rule for TCP 3260 on the path B address
      WitnessLun    - removes the Witness LUN mapping from cluster-target
    Initiator-side fault (run on SRV-CLN01):
      MpioPolicy    - sets every MPIO disk and the global default to Fail Over Only
    -Fault TargetAll applies all four target-side faults.

.PARAMETER Fault
    One of IqnAcl, ListenerPathA, FirewallPathB, WitnessLun, TargetAll, MpioPolicy.

.PARAMETER PathAAddress
    Target path A address. Default 10.0.110.50.

.PARAMETER PathBAddress
    Target path B address. Default 10.0.111.50.

.PARAMETER WitnessPath
    Witness VHDX path. Default E:\iSCSI\Witness.vhdx.

.EXAMPLE
    .\Invoke-LabIscsiFault.ps1 -Fault TargetAll -WhatIf

.NOTES
    Lab: win-lab-04-03-03-iscsi-path-troubleshooting. Reset by reverting the 'Multipath-OK' checkpoints.
    Static review only - not executed.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory)]
    [ValidateSet('IqnAcl', 'ListenerPathA', 'FirewallPathB', 'WitnessLun', 'TargetAll', 'MpioPolicy')]
    [string]$Fault,
    [ipaddress]$PathAAddress = '10.0.110.50',
    [ipaddress]$PathBAddress = '10.0.111.50',
    [ValidatePattern('^[A-Za-z]:\\.+\.vhdx$')][string]$WitnessPath = 'E:\iSCSI\Witness.vhdx'
)

$ErrorActionPreference = 'Stop'
$targetName = 'cluster-target'
$selected = if ($Fault -eq 'TargetAll') { 'IqnAcl', 'ListenerPathA', 'FirewallPathB', 'WitnessLun' } else { @($Fault) }

foreach ($f in $selected) {
    switch ($f) {
        'IqnAcl' {
            $t = Get-IscsiServerTarget -TargetName $targetName
            $ids = $t.InitiatorIds | ForEach-Object { $_.ToString() } |
                ForEach-Object { $_ -replace 'srv-cln02', 'srv-cln2' }
            if ($PSCmdlet.ShouldProcess($targetName, 'Replace SRV-CLN02 IQN with a mistyped IQN')) {
                Set-IscsiServerTarget -TargetName $targetName -InitiatorIds $ids
            }
        }
        'ListenerPathA' {
            if ($PSCmdlet.ShouldProcess($PathAAddress.IPAddressToString, 'Disable iSCSI listener')) {
                Set-IscsiTargetServerSetting -IP $PathAAddress.IPAddressToString -Enable $false
            }
        }
        'FirewallPathB' {
            if ($PSCmdlet.ShouldProcess($PathBAddress.IPAddressToString, 'Add inbound block rule TCP 3260')) {
                New-NetFirewallRule -DisplayName 'Storage hardening - block 3260' -Direction Inbound -Protocol TCP `
                    -LocalPort 3260 -LocalAddress $PathBAddress.IPAddressToString -Action Block -Profile Any | Out-Null
            }
        }
        'WitnessLun' {
            if ($PSCmdlet.ShouldProcess($WitnessPath, "Remove mapping from $targetName")) {
                Remove-IscsiVirtualDiskTargetMapping -TargetName $targetName -Path $WitnessPath
            }
        }
        'MpioPolicy' {
            if ($PSCmdlet.ShouldProcess('MSDSM', 'Set global default and all MPIO disks to Fail Over Only')) {
                Set-MSDSMGlobalDefaultLoadBalancePolicy -Policy FOO
                $disks = (& mpclaim.exe -s -d) | Select-String -Pattern 'MPIO Disk(\d+)' |
                    ForEach-Object { $_.Matches[0].Groups[1].Value }
                foreach ($n in $disks) { & mpclaim.exe -l -d $n 1 | Out-Null }   # 1 = Fail Over Only
            }
        }
    }
}
Write-Output "Fault(s) applied: $($selected -join ', '). Restore with the 'Multipath-OK' checkpoint."
