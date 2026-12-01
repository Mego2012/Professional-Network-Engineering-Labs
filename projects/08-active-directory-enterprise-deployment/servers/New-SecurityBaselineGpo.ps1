<#
.SYNOPSIS
    Creates the GPO baseline of project 08-active-directory-enterprise-deployment.

.DESCRIPTION
    Domain password/lockout policy (Set-ADDefaultDomainPasswordPolicy) plus three GPOs
    built from registry-based settings with Set-GPRegistryValue:

      CORP-DC-Baseline         (linked to OU=Domain Controllers)
        LDAP server signing required, LDAP channel binding when supported,
        SMB server signing required, NTLM auditing, LSA protection.
      CORP-Member-Baseline     (linked to OU=CORP)
        SMB client signing required, WDigest off, LSA protection, LLMNR off,
        NTLM outgoing auditing.
      CORP-Tier0-Logon-Restrict (linked to OU=Domain Controllers and OU=PAW)
        Created empty and documented: the "Deny log on locally/through RDP" user
        rights for Tier 1/2 groups are Security Settings (GptTmpl.inf) that have
        no PowerShell cmdlet; set them in GPMC as listed in README section 7.

    Static review only - not executed on an emulator.

.EXAMPLE
    .\New-SecurityBaselineGpo.ps1 -WhatIf
#>
#Requires -Version 5.1
#Requires -Modules ActiveDirectory, GroupPolicy
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [ValidateRange(12, 64)][int]$MinPasswordLength = 14,
    [ValidateRange(0, 50)][int]$LockoutThreshold = 10
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$domain = Get-ADDomain
$root = $domain.DistinguishedName

if ($PSCmdlet.ShouldProcess($domain.DNSRoot, "Default password policy: min $MinPasswordLength, lockout $LockoutThreshold")) {
    Set-ADDefaultDomainPasswordPolicy -Identity $domain.DNSRoot -MinPasswordLength $MinPasswordLength `
        -ComplexityEnabled $true -PasswordHistoryCount 24 -MaxPasswordAge 365.00:00:00 -MinPasswordAge 1.00:00:00 `
        -LockoutThreshold $LockoutThreshold -LockoutDuration 00:15:00 -LockoutObservationWindow 00:15:00
}

function Set-Baseline {
    [CmdletBinding(SupportsShouldProcess = $true)]
    param([string]$Gpo, [object[]]$Settings, [string[]]$LinkTargets)
    if (-not (Get-GPO -Name $Gpo -ErrorAction SilentlyContinue) -and $PSCmdlet.ShouldProcess($Gpo, 'Create GPO')) {
        New-GPO -Name $Gpo -Comment 'Project 08 security baseline' | Out-Null
    }
    foreach ($s in $Settings) {
        if ($PSCmdlet.ShouldProcess("$Gpo : $($s[0])\$($s[1])", "Set $($s[2]) = $($s[3])")) {
            Set-GPRegistryValue -Name $Gpo -Key $s[0] -ValueName $s[1] -Type $s[2] -Value $s[3] | Out-Null
        }
    }
    foreach ($t in $LinkTargets) {
        $linked = (Get-GPInheritance -Target $t).GpoLinks | Where-Object { $_.DisplayName -eq $Gpo }
        if (-not $linked -and $PSCmdlet.ShouldProcess($t, "Link $Gpo")) {
            New-GPLink -Name $Gpo -Target $t -LinkEnabled Yes | Out-Null
        }
    }
}

$lsa = 'HKLM\SYSTEM\CurrentControlSet\Control\Lsa'
$dcSettings = @(
    , @('HKLM\SYSTEM\CurrentControlSet\Services\NTDS\Parameters', 'LDAPServerIntegrity', 'DWord', 2)
    , @('HKLM\SYSTEM\CurrentControlSet\Services\NTDS\Parameters', 'LdapEnforceChannelBinding', 'DWord', 1)
    , @('HKLM\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters', 'RequireSecuritySignature', 'DWord', 1)
    , @("$lsa\MSV1_0", 'AuditReceivingNTLMTraffic', 'DWord', 2)
    , @('HKLM\SYSTEM\CurrentControlSet\Services\Netlogon\Parameters', 'AuditNTLMInDomain', 'DWord', 7)
    , @($lsa, 'RunAsPPL', 'DWord', 1)
)
$memberSettings = @(
    , @('HKLM\SYSTEM\CurrentControlSet\Services\LanmanWorkstation\Parameters', 'RequireSecuritySignature', 'DWord', 1)
    , @("$lsa\WDigest", 'UseLogonCredential', 'DWord', 0)
    , @($lsa, 'RunAsPPL', 'DWord', 1)
    , @('HKLM\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient', 'EnableMulticast', 'DWord', 0)
    , @("$lsa\MSV1_0", 'AuditReceivingNTLMTraffic', 'DWord', 2)
)

Set-Baseline -Gpo 'CORP-DC-Baseline' -Settings $dcSettings -LinkTargets @("OU=Domain Controllers,$root")
Set-Baseline -Gpo 'CORP-Member-Baseline' -Settings $memberSettings -LinkTargets @("OU=CORP,$root")
Set-Baseline -Gpo 'CORP-Tier0-Logon-Restrict' -Settings @() -LinkTargets @("OU=Domain Controllers,$root", "OU=PAW,OU=Tier0,OU=Admin,OU=CORP,$root")

Write-Output 'Now set the user rights in CORP-Tier0-Logon-Restrict in GPMC (README section 7), then gpupdate /force on DCs.'
