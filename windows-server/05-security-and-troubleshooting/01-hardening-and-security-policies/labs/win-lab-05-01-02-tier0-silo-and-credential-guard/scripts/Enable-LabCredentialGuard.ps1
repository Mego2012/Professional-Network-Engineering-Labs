<#
.SYNOPSIS
    Enables virtualization-based security, Credential Guard and LSA protection on the local computer.

.DESCRIPTION
    Writes the documented registry values behind the "Turn On Virtualization Based Security"
    policy and the LSA protection setting:
      HKLM\SYSTEM\CurrentControlSet\Control\DeviceGuard  EnableVirtualizationBasedSecurity = 1
                                                         RequirePlatformSecurityFeatures   = 1 (Secure Boot) or 3 (Secure Boot + DMA)
      HKLM\SYSTEM\CurrentControlSet\Control\Lsa          LsaCfgFlags = 2 (Credential Guard without UEFI lock)
                                                         RunAsPPL    = 1 (LSA protection)
    The lab uses "without UEFI lock" so that the setting can be reverted from the registry.
    A restart is required. Use -Status to only report the current state (read-only).
    In production deliver the same settings by GPO or Intune. Supports -WhatIf and -Confirm.

.PARAMETER RequireDmaProtection
    Require Secure Boot AND DMA protection (value 3). Most virtual machines cannot satisfy this.

.PARAMETER Status
    Only report Win32_DeviceGuard state; change nothing.

.EXAMPLE
    .\Enable-LabCredentialGuard.ps1 -Status

.EXAMPLE
    .\Enable-LabCredentialGuard.ps1 -WhatIf

.NOTES
    Lab: win-lab-05-01-02-tier0-silo-and-credential-guard. Run elevated on PAW01 and SRV01.
    The VM must be Generation 2 with Secure Boot and a virtual TPM; check the Credential Guard
    requirements page for your hypervisor. Credential Guard is not supported on domain controllers.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [Parameter()]
    [switch]$RequireDmaProtection,

    [Parameter()]
    [switch]$Status
)

function Get-GuardState {
    $guard = Get-CimInstance -Namespace 'root\Microsoft\Windows\DeviceGuard' -ClassName 'Win32_DeviceGuard' -ErrorAction SilentlyContinue
    $lsa = Get-ItemProperty -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa' -ErrorAction SilentlyContinue
    [pscustomobject]@{
        ComputerName                = $env:COMPUTERNAME
        VbsStatus                   = $guard.VirtualizationBasedSecurityStatus   # 0 off, 1 configured, 2 running
        CredentialGuardConfigured   = [bool]($guard.SecurityServicesConfigured -contains 1)
        CredentialGuardRunning      = [bool]($guard.SecurityServicesRunning -contains 1)
        AvailableSecurityProperties = ($guard.AvailableSecurityProperties -join ',')
        LsaCfgFlags                 = $lsa.LsaCfgFlags
        RunAsPPL                    = $lsa.RunAsPPL
    }
}

if ($Status) {
    Get-GuardState
    return
}

$platform = if ($RequireDmaProtection) { 3 } else { 1 }
$settings = @(
    @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard'; Name = 'EnableVirtualizationBasedSecurity'; Value = 1 },
    @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard'; Name = 'RequirePlatformSecurityFeatures'; Value = $platform },
    @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa'; Name = 'LsaCfgFlags'; Value = 2 },
    @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\Lsa'; Name = 'RunAsPPL'; Value = 1 }
)

try {
    $os = Get-CimInstance -ClassName Win32_OperatingSystem
    if ($os.ProductType -eq 2) {
        throw 'This computer is a domain controller; Credential Guard does not protect AD DS secrets. Protect DCs through Tier 0 isolation.'
    }
    foreach ($s in $settings) {
        if ($PSCmdlet.ShouldProcess("$($s.Path)\$($s.Name)", "Set DWORD to $($s.Value)")) {
            if (-not (Test-Path -Path $s.Path)) { New-Item -Path $s.Path -Force | Out-Null }
            New-ItemProperty -Path $s.Path -Name $s.Name -Value $s.Value -PropertyType DWord -Force -ErrorAction Stop | Out-Null
        }
    }
    Write-Warning -Message 'Restart the computer, then run this script with -Status to confirm CredentialGuardRunning = True.'
    Get-GuardState
}
catch {
    Write-Error -Message "Credential Guard configuration failed: $($_.Exception.Message)"
    exit 1
}
