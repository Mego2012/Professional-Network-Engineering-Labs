<#
.SYNOPSIS
    Injects or removes the server-side faults of the update and patch troubleshooting drill
    (ksc-lab-05-03). For isolated lab environments only.

.DESCRIPTION
    Faults:
      * DiskFull (run on KSC01) - creates a large placeholder file on the drive that holds the
                                  KSC shared folder (default D:) so that less than -LeaveFreeGB
                                  remains; repository downloads then fail for lack of space.
      * WsusGpo  (run on DC01)  - creates and links a GPO "LAB-FAULT Legacy WSUS" that points
                                  Windows Update clients to a WSUS server that no longer exists
                                  (http://wsus.corp.example.com:8530). This competes with Windows
                                  Update management through KSC.
    -Restore removes the placeholder file or the GPO.
    Supports -WhatIf / -Confirm. Needs local admin (DiskFull) or GPO rights (WsusGpo).

.EXAMPLE
    .\Invoke-KscUpdateFault.ps1 -Fault DiskFull -WhatIf

.EXAMPLE
    .\Invoke-KscUpdateFault.ps1 -Fault WsusGpo -Restore

.NOTES
    Lab: ksc-lab-05-03-update-and-patch-troubleshooting. Validation status: static review.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateSet('DiskFull', 'WsusGpo')]
    [string]$Fault,
    [switch]$Restore,
    [ValidatePattern('^[A-Za-z]$')]
    [string]$DriveLetter = 'D',
    [ValidateRange(0, 100)]
    [int]$LeaveFreeGB = 1,
    [string]$GpoName = 'LAB-FAULT Legacy WSUS',
    [string]$TargetOu = 'OU=Workstations,OU=HQ,DC=corp,DC=example,DC=com',
    [string]$WsusUrl = 'http://wsus.corp.example.com:8530'
)

$ErrorActionPreference = 'Stop'

switch ($Fault) {
    'DiskFull' {
        $file = '{0}:\LAB-FAULT-placeholder.bin' -f $DriveLetter
        if ($Restore) {
            if ($PSCmdlet.ShouldProcess($file, 'Delete placeholder file')) { Remove-Item -LiteralPath $file -Force -ErrorAction SilentlyContinue }
            return
        }
        $vol = Get-Volume -DriveLetter $DriveLetter
        $bytes = [int64]$vol.SizeRemaining - ([int64]$LeaveFreeGB * 1GB)
        if ($bytes -le 0) { throw "Drive $DriveLetter already has less than $LeaveFreeGB GB free." }
        if ($PSCmdlet.ShouldProcess($file, ('Create placeholder of {0:N1} GB' -f ($bytes / 1GB)))) {
            $fs = [System.IO.File]::Create($file)
            try { $fs.SetLength($bytes) } finally { $fs.Dispose() }
            Write-Output ('Free space now: {0:N1} GB' -f ((Get-Volume -DriveLetter $DriveLetter).SizeRemaining / 1GB))
        }
    }
    'WsusGpo' {
        Import-Module GroupPolicy
        if ($Restore) {
            if ($PSCmdlet.ShouldProcess($GpoName, 'Remove GPO')) { Remove-GPO -Name $GpoName -ErrorAction SilentlyContinue }
            return
        }
        if ($PSCmdlet.ShouldProcess($GpoName, "Create GPO pointing Windows Update to $WsusUrl and link it to $TargetOu")) {
            $gpo = New-GPO -Name $GpoName -Comment 'Lab fault ksc-lab-05-03: leftover WSUS settings'
            $wu = 'HKLM\Software\Policies\Microsoft\Windows\WindowsUpdate'
            Set-GPRegistryValue -Guid $gpo.Id -Key $wu -ValueName 'WUServer' -Type String -Value $WsusUrl | Out-Null
            Set-GPRegistryValue -Guid $gpo.Id -Key $wu -ValueName 'WUStatusServer' -Type String -Value $WsusUrl | Out-Null
            Set-GPRegistryValue -Guid $gpo.Id -Key "$wu\AU" -ValueName 'UseWUServer' -Type DWord -Value 1 | Out-Null
            New-GPLink -Guid $gpo.Id -Target $TargetOu -LinkEnabled Yes | Out-Null
            Write-Output "GPO '$GpoName' linked to $TargetOu. Run gpupdate /force on the clients."
        }
    }
}
