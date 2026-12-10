<#
.SYNOPSIS
    Reports account-hygiene findings in an OU and optionally disables stale users.

.DESCRIPTION
    Implements Task 5 of lab win-lab-02-02-02-identity-lifecycle-automation. Findings (one object per account
    and finding):
      Inactive        : Search-ADAccount -AccountInactive -TimeSpan <Days> (based on lastLogonTimestamp,
                        replicated with up to ~14 days of lag - never use it for exact dates)
      NeverLoggedOn   : enabled, created more than <Days> ago, lastLogonTimestamp empty
      PasswordNeverExpires, PasswordNotRequired, Expired, Disabled-in-active-OU
    -DisableInactive disables Inactive/NeverLoggedOn users (ShouldProcess) and moves them to OU=Disabled.

.PARAMETER SearchBase
    OU to examine. Default OU=Users,OU=Corp,DC=corp,DC=example,DC=com

.PARAMETER Days
    Inactivity threshold. Default 90.

.PARAMETER DisableInactive
    Disable and move inactive / never-used users.

.EXAMPLE
    .\Get-LabStaleAccount.ps1 | Sort-Object Finding | Format-Table

.NOTES
    Lab: win-lab-02-02-02-identity-lifecycle-automation. Validation status: static review - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidatePattern('^OU=.+,DC=.+$')]
    [string]$SearchBase = 'OU=Users,OU=Corp,DC=corp,DC=example,DC=com',

    [ValidateRange(1, 3650)]
    [int]$Days = 90,

    [switch]$DisableInactive
)

$ErrorActionPreference = 'Stop'
Import-Module ActiveDirectory
$cut = (Get-Date).AddDays(-$Days)
$disabledOU = $SearchBase -replace '^OU=Users,', 'OU=Disabled,'
$p = 'lastLogonTimestamp', 'whenCreated', 'PasswordNeverExpires', 'PasswordNotRequired', 'AccountExpirationDate'

$find = [System.Collections.Generic.List[object]]::new()
function Add-Finding ($User, [string]$Finding) {
    $last = if ($User.lastLogonTimestamp) { [datetime]::FromFileTime($User.lastLogonTimestamp) } else { $null }
    $find.Add([pscustomobject]@{ SamAccountName = $User.SamAccountName; Finding = $Finding; Enabled = $User.Enabled
        LastLogonApprox = $last; Created = $User.whenCreated; DistinguishedName = $User.DistinguishedName })
}

foreach ($u in Search-ADAccount -AccountInactive -TimeSpan (New-TimeSpan -Days $Days) -UsersOnly -SearchBase $SearchBase |
        Where-Object Enabled | Get-ADUser -Properties $p) { Add-Finding $u 'Inactive' }
foreach ($u in Get-ADUser -SearchBase $SearchBase -Filter 'Enabled -eq $true' -Properties $p) {
    if (-not $u.lastLogonTimestamp -and $u.whenCreated -lt $cut) { Add-Finding $u 'NeverLoggedOn' }
    if ($u.PasswordNeverExpires) { Add-Finding $u 'PasswordNeverExpires' }
    if ($u.PasswordNotRequired) { Add-Finding $u 'PasswordNotRequired' }
    if ($u.AccountExpirationDate -and $u.AccountExpirationDate -lt (Get-Date)) { Add-Finding $u 'Expired' }
}
foreach ($u in Get-ADUser -SearchBase $SearchBase -Filter 'Enabled -eq $false' -Properties $p) { Add-Finding $u 'Disabled-in-active-OU' }

if ($DisableInactive) {
    foreach ($f in $find | Where-Object Finding -In 'Inactive', 'NeverLoggedOn' | Sort-Object SamAccountName -Unique) {
        if ($PSCmdlet.ShouldProcess($f.SamAccountName, "Disable and move to $disabledOU")) {
            Disable-ADAccount -Identity $f.DistinguishedName
            Set-ADUser -Identity $f.DistinguishedName -Description ("Disabled stale {0:yyyy-MM-dd} ({1})" -f (Get-Date), $f.Finding)
            Move-ADObject -Identity $f.DistinguishedName -TargetPath $disabledOU
        }
    }
}
$find
