<#
.SYNOPSIS
    Removes SMBv1 and requires SMB signing on the local server.

.DESCRIPTION
    Applies the SMB part of the lab baseline: disables the SMB1 protocol, uninstalls the
    FS-SMB1 feature where present (Windows Server), requires SMB signing for server and
    client, disables insecure guest logons and optionally enables encryption on named shares.
    In production deliver the same settings by GPO; this script exists so the effect can be
    observed and reverted quickly in the lab. Supports -WhatIf and -Confirm.

.PARAMETER EncryptShare
    Names of shares that must require SMB encryption.

.EXAMPLE
    .\Set-LabSmbHardening.ps1 -WhatIf

.EXAMPLE
    .\Set-LabSmbHardening.ps1 -EncryptShare Finance -Verbose

.NOTES
    Lab: win-lab-05-01-baseline-hardening-and-laps. Run elevated on SRV01.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [Parameter()]
    [ValidatePattern('^[A-Za-z0-9 _.$-]{1,80}$')]
    [string[]]$EncryptShare = @()
)

try {
    if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Disable SMB1 and require SMB signing (server and client)')) {
        Set-SmbServerConfiguration -EnableSMB1Protocol $false -RequireSecuritySignature $true -Force -ErrorAction Stop
        Set-SmbClientConfiguration -RequireSecuritySignature $true -EnableInsecureGuestLogons $false -Force -ErrorAction Stop
        Write-Verbose -Message 'SMB server and client configuration updated.'
    }

    $smb1Feature = Get-WindowsFeature -Name 'FS-SMB1' -ErrorAction SilentlyContinue
    if ($smb1Feature -and $smb1Feature.Installed) {
        if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Uninstall Windows feature FS-SMB1 (reboot required)')) {
            Uninstall-WindowsFeature -Name 'FS-SMB1' -ErrorAction Stop | Out-Null
            Write-Warning -Message 'FS-SMB1 removed. Restart the server to complete removal.'
        }
    }

    foreach ($share in $EncryptShare) {
        if ($PSCmdlet.ShouldProcess($share, 'Require SMB encryption on share')) {
            Set-SmbShare -Name $share -EncryptData $true -Force -ErrorAction Stop
        }
    }

    Get-SmbServerConfiguration | Select-Object -Property EnableSMB1Protocol, RequireSecuritySignature, EncryptData
}
catch {
    Write-Error -Message "SMB hardening failed: $($_.Exception.Message)"
    exit 1
}
