<#
.SYNOPSIS
    Security+ lab 03-03: compare each user's group memberships with the role baseline and report privilege creep
    (groups not justified by the current role) and service accounts with static passwords.
#>
[CmdletBinding()]
param([string]$BaselineCsv = '.\role-baseline.csv')    # columns: Role,Group
Import-Module ActiveDirectory
$baseline = Import-Csv $BaselineCsv | Group-Object Role -AsHashTable -AsString

Get-ADUser -Filter 'Enabled -eq $true' -Properties Title, MemberOf | ForEach-Object {
    $allowed = @($baseline[$_.Title].Group)
    $groups  = $_.MemberOf | ForEach-Object { (Get-ADGroup $_).Name }
    $extra   = $groups | Where-Object { $_ -notin $allowed -and $_ -ne 'Domain Users' }
    if ($extra) { [pscustomobject]@{ User = $_.SamAccountName; Role = $_.Title; Creep = $extra -join ', ' } }
} | Format-Table -AutoSize

# Service accounts that are ordinary users with never-expiring passwords and SPNs = candidates for gMSA
Get-ADUser -Filter 'ServicePrincipalName -like "*"' -Properties ServicePrincipalName, PasswordNeverExpires, PasswordLastSet |
    Select-Object SamAccountName, PasswordNeverExpires, PasswordLastSet, @{n = 'SPNs'; e = { $_.ServicePrincipalName -join ';' } }
