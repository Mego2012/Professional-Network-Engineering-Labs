<#
.SYNOPSIS
    Reports risky user-account security options in the domain (read-only).

.DESCRIPTION
    Lists enabled user accounts that have any of these properties and explains the risk:
      PasswordNeverExpires, PasswordNotRequired, DoesNotRequirePreAuth (AS-REP roasting),
      AllowReversiblePasswordEncryption, UseDESKeyOnly, an SPN on a user account (Kerberoasting
      target), Kerberos encryption types that allow RC4 or are unset, and privileged accounts
      (adminCount = 1) that are NOT marked "Account is sensitive and cannot be delegated".
    Nothing is changed. Output can be exported to CSV for the change board.

.PARAMETER SearchBase
    Distinguished name to search. Default: the whole domain.

.PARAMETER CsvPath
    Optional CSV output path.

.EXAMPLE
    .\Get-LabAccountSecurityReport.ps1 | Format-Table -AutoSize

.NOTES
    Lab: win-lab-05-02-02-password-policy-and-ntlm-restriction. Requires the ActiveDirectory module.
#>
[CmdletBinding()]
param(
    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$SearchBase = (Get-ADDomain).DistinguishedName,

    [Parameter()]
    [ValidatePattern('\.csv$')]
    [string]$CsvPath
)

$properties = 'PasswordNeverExpires', 'PasswordNotRequired', 'DoesNotRequirePreAuth', 'AllowReversiblePasswordEncryption',
'UseDESKeyOnly', 'ServicePrincipalNames', 'KerberosEncryptionType', 'AccountNotDelegated', 'adminCount', 'PasswordLastSet'

$findings = foreach ($u in Get-ADUser -Filter 'Enabled -eq $true' -SearchBase $SearchBase -Properties $properties) {
    $issues = [System.Collections.Generic.List[string]]::new()
    if ($u.PasswordNeverExpires) { $issues.Add('PasswordNeverExpires') }
    if ($u.PasswordNotRequired) { $issues.Add('PasswordNotRequired') }
    if ($u.DoesNotRequirePreAuth) { $issues.Add('NoPreAuth (AS-REP roastable)') }
    if ($u.AllowReversiblePasswordEncryption) { $issues.Add('ReversibleEncryption') }
    if ($u.UseDESKeyOnly) { $issues.Add('DESOnly') }
    if ($u.ServicePrincipalNames.Count -gt 0) { $issues.Add('SPN on user (Kerberoastable)') }
    $etypes = "$($u.KerberosEncryptionType)"
    if ($u.ServicePrincipalNames.Count -gt 0 -and ($etypes -match 'RC4' -or $etypes -eq 'None' -or -not $etypes)) {
        $issues.Add("EncTypes=$(if ($etypes) { $etypes } else { 'unset' })")
    }
    if ($u.adminCount -eq 1 -and -not $u.AccountNotDelegated) { $issues.Add('Privileged but delegable') }

    if ($issues.Count -gt 0) {
        [pscustomobject]@{
            SamAccountName  = $u.SamAccountName
            PasswordLastSet = $u.PasswordLastSet
            Issues          = $issues -join '; '
        }
    }
}

if ($CsvPath) { $findings | Export-Csv -Path $CsvPath -NoTypeInformation -Encoding UTF8 }
$findings
