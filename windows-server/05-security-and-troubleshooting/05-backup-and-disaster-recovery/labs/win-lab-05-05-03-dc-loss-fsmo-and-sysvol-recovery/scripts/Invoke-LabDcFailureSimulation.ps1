<#
.SYNOPSIS
    Instructor script (Hyper-V host): simulates the permanent loss of DC01 and damages SYSVOL on DC02.

.DESCRIPTION
    1. Turns DC01 off hard and disables its automatic start ("the hardware is gone").
    2. Through PowerShell Direct (no network needed) deletes the Machine folder of the GPO named
       -DamagedGpo from SYSVOL on DC02, so the GPO is inconsistent (AD part present, SYSVOL part missing).
    3. Optionally (-StaleMember) reverts SRV02 to an older checkpoint so that its machine password no
       longer matches AD (secure-channel failure after the DR).
    Credentials for PowerShell Direct are requested with Get-Credential. Run only in the isolated lab
    after taking the checkpoint 'pre-05-05-03' of every VM. Supports -WhatIf and -Confirm.

.PARAMETER DamagedGpo
    Display name of the GPO to damage. Default: SEC-Baseline-MemberServer.

.PARAMETER StaleMember
    Also revert SRV02 to the checkpoint named in -StaleCheckpoint.

.PARAMETER StaleCheckpoint
    Old SRV02 checkpoint (taken at least 30 days of machine-password age ago, or before a manual
    Reset-ComputerMachinePassword). Default: srv02-old.

.EXAMPLE
    .\Invoke-LabDcFailureSimulation.ps1 -WhatIf

.EXAMPLE
    .\Invoke-LabDcFailureSimulation.ps1 -StaleMember

.NOTES
    Lab: win-lab-05-05-03-dc-loss-fsmo-and-sysvol-recovery. Run elevated on the Hyper-V host.
    Requires the Hyper-V PowerShell module and Windows guests (PowerShell Direct).
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$DamagedGpo = 'SEC-Baseline-MemberServer',

    [Parameter()]
    [switch]$StaleMember,

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$StaleCheckpoint = 'srv02-old'
)

Import-Module -Name Hyper-V -ErrorAction Stop
try {
    if ($PSCmdlet.ShouldProcess('DC01', 'Turn off and disable automatic start')) {
        Stop-VM -Name DC01 -TurnOff -Force -ErrorAction Stop
        Set-VM -Name DC01 -AutomaticStartAction Nothing
    }

    if ($PSCmdlet.ShouldProcess("DC02 SYSVOL ($DamagedGpo)", 'Delete the GPO Machine folder')) {
        $cred = Get-Credential -Message 'Domain Admin credential for PowerShell Direct to DC02'
        Invoke-Command -VMName DC02 -Credential $cred -ErrorAction Stop -ArgumentList $DamagedGpo -ScriptBlock {
            param($Name)
            $gpo = Get-GPO -Name $Name -ErrorAction Stop
            $folder = "C:\Windows\SYSVOL\domain\Policies\{$($gpo.Id)}\Machine"
            Remove-Item -Path $folder -Recurse -Force -ErrorAction Stop
        }
    }

    if ($StaleMember -and $PSCmdlet.ShouldProcess('SRV02', "Revert to old checkpoint '$StaleCheckpoint'")) {
        Restore-VMSnapshot -VMName SRV02 -Name $StaleCheckpoint -Confirm:$false -ErrorAction Stop
        Start-VM -Name SRV02
    }
    Write-Warning -Message ('DC01 lost at {0:s}. Start the DR clock now.' -f (Get-Date))
}
catch {
    Write-Error -Message "Failure simulation failed: $($_.Exception.Message)"
    exit 1
}
