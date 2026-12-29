<#
.SYNOPSIS
    PRP report for an RODC, optional prepopulation, and the "stolen RODC" response (reset revealed accounts).

.DESCRIPTION
    Implements Tasks 4-6 of lab win-lab-02-01-04-rodc-install-and-prp-basics. Run on DC01 (writable DC) as Domain Admin.
      Default            : lists Allowed, Denied, Revealed and Authenticated principals of the RODC.
      -Prepopulate <ids> : replicates the secrets of the given users/computers to the RODC (Sync-ADObject -PasswordOnly).
      -CompromiseResponse: resets every revealed USER to a random password (change required at next logon) and
                           lists every revealed COMPUTER whose secure channel must be reset; prints the list for the record.
                           Run it with -WhatIf first.

.PARAMETER Rodc
    Name of the RODC. Default RODC01.

.PARAMETER Prepopulate
    sAMAccountNames to prepopulate (computers end with $).

.PARAMETER CompromiseResponse
    Reset what the RODC has revealed.

.EXAMPLE
    .\Get-LabRodcSecretReport.ps1 -Prepopulate 'rodcuser1', 'CL01$' -WhatIf

.NOTES
    Lab: win-lab-02-01-04-rodc-install-and-prp-basics. Validation status: static review - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateNotNullOrEmpty()]
    [string]$Rodc = 'RODC01',

    [string[]]$Prepopulate,

    [switch]$CompromiseResponse
)

$ErrorActionPreference = 'Stop'
Import-Module ActiveDirectory
$writable = (Get-ADDomainController -Discover -Writable).HostName[0]

foreach ($id in $Prepopulate) {
    $obj = Get-ADObject -Filter "sAMAccountName -eq '$id'"
    if (-not $obj) { Write-Warning "$id not found"; continue }
    if ($PSCmdlet.ShouldProcess($id, "Prepopulate secret on $Rodc from $writable")) {
        Sync-ADObject -Object $obj.DistinguishedName -Source $writable -Destination $Rodc -PasswordOnly
    }
}

$report = @(
    Get-ADDomainControllerPasswordReplicationPolicy -Identity $Rodc -Allowed | Select-Object @{ n = 'Category'; e = { 'Allowed' } }, Name, ObjectClass
    Get-ADDomainControllerPasswordReplicationPolicy -Identity $Rodc -Denied | Select-Object @{ n = 'Category'; e = { 'Denied' } }, Name, ObjectClass
    Get-ADDomainControllerPasswordReplicationPolicyUsage -Identity $Rodc -RevealedAccounts | Select-Object @{ n = 'Category'; e = { 'Revealed' } }, Name, ObjectClass
    Get-ADDomainControllerPasswordReplicationPolicyUsage -Identity $Rodc -AuthenticatedAccounts | Select-Object @{ n = 'Category'; e = { 'Authenticated' } }, Name, ObjectClass
)

if ($CompromiseResponse) {
    $revealed = $report | Where-Object { $_.Category -eq 'Revealed' -and $_.Name -notlike 'krbtgt_*' -and $_.Name -ne $Rodc }
    foreach ($acct in $revealed) {
        if ($acct.ObjectClass -eq 'user' -and $PSCmdlet.ShouldProcess($acct.Name, 'Reset to a random password, require change at next logon')) {
            # The stolen RODC holds the OLD hash: only a real reset makes it worthless. The random value is never shown;
            # the help desk sets a temporary password when the user calls.
            $bytes = [byte[]]::new(24); [System.Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
            $random = ConvertTo-SecureString -String ([Convert]::ToBase64String($bytes) + 'a1!') -AsPlainText -Force
            Set-ADAccountPassword -Identity $acct.Name -Reset -NewPassword $random
            Set-ADUser -Identity $acct.Name -ChangePasswordAtLogon $true
        }
        if ($acct.ObjectClass -eq 'computer') {
            Write-Warning "Computer $($acct.Name): reset its secure channel (Reset-ComputerMachinePassword or Test-ComputerSecureChannel -Repair on the computer)."
        }
    }
    Write-Output 'Next: delete the RODC computer account (ADUC offers to reset the revealed passwords) and its server object in Sites and Services.'
}

$report
