<#
.SYNOPSIS
    Fix for TS-VBR-002: resets the Veeam guest processing account and applies a dedicated password policy.

.DESCRIPTION
    Run on a domain controller (or a host with RSAT AD tools) as a member of Domain Admins.
      1. Shows the account state (PasswordExpired, PasswordLastSet, LockedOut).
      2. Resets the password from a secure prompt (typed twice, compared in memory) and unlocks the account.
      3. Optionally (-ApplyFineGrainedPolicy) creates/updates fine-grained password policy
         'PSO-VBR-Service' (MaxPasswordAge 365 days, length 20) and applies it to the account, so the
         account no longer expires with the user policy but is still rotated on a documented schedule.
    After this script, update the same password in Veeam Credentials Manager on the backup server
    (console: main menu > Credentials and Passwords > Datacenter Credentials > edit CORP\svc-vbr-guest),
    then restart the job. In VBR v12 and later a group Managed Service Account (gMSA) can be used for
    guest processing instead - check the requirements in the Help Center.

.PARAMETER Identity
    Account name (default svc-vbr-guest).

.PARAMETER ApplyFineGrainedPolicy
    Create/apply PSO-VBR-Service to the account.

.EXAMPLE
    .\Repair-VbrGuestAccount.ps1 -WhatIf

.EXAMPLE
    .\Repair-VbrGuestAccount.ps1 -ApplyFineGrainedPolicy

.NOTES
    Ticket: TS-VBR-002. Validation status: static review.
    Veeam PowerShell reference: https://helpcenter.veeam.com/docs/vbr/powershell/
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [string]$Identity = 'svc-vbr-guest',

    [switch]$ApplyFineGrainedPolicy
)

$ErrorActionPreference = 'Stop'
Import-Module ActiveDirectory

$user = Get-ADUser -Identity $Identity -Properties PasswordExpired, PasswordLastSet, LockedOut, PasswordNeverExpires
$user | Select-Object SamAccountName, Enabled, LockedOut, PasswordExpired, PasswordLastSet | Format-List | Out-Host

if ($PSCmdlet.ShouldProcess($Identity, 'Reset password from secure prompt and unlock')) {
    $pw1 = Read-Host -AsSecureString -Prompt "New password for $Identity"
    $pw2 = Read-Host -AsSecureString -Prompt 'Repeat the password'
    $same = [System.Net.NetworkCredential]::new('', $pw1).Password -ceq [System.Net.NetworkCredential]::new('', $pw2).Password
    if (-not $same) { throw 'Passwords do not match; nothing changed.' }
    Set-ADAccountPassword -Identity $Identity -Reset -NewPassword $pw1
    Unlock-ADAccount -Identity $Identity
}

if ($ApplyFineGrainedPolicy) {
    $psoName = 'PSO-VBR-Service'
    $pso = Get-ADFineGrainedPasswordPolicy -Filter "Name -eq '$psoName'"
    if (-not $pso -and $PSCmdlet.ShouldProcess($psoName, 'Create fine-grained password policy (365 days, length 20)')) {
        New-ADFineGrainedPasswordPolicy -Name $psoName -Precedence 10 -MaxPasswordAge '365.00:00:00' `
            -MinPasswordLength 20 -ComplexityEnabled $true -LockoutThreshold 0 -PasswordHistoryCount 24 `
            -MinPasswordAge '1.00:00:00' -ReversibleEncryptionEnabled $false
    }
    if ($PSCmdlet.ShouldProcess($Identity, "Apply $psoName")) {
        Add-ADFineGrainedPasswordPolicySubject -Identity $psoName -Subjects $Identity
    }
}

Get-ADUser -Identity $Identity -Properties PasswordExpired, PasswordLastSet, 'msDS-ResultantPSO' |
    Select-Object SamAccountName, PasswordExpired, PasswordLastSet, 'msDS-ResultantPSO'
Write-Warning 'Now update CORP\svc-vbr-guest in Veeam Credentials Manager and retry the job.'
