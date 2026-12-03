<#
.SYNOPSIS
    Shows which computers an OU-based KSC profile activation rule or moving rule would match,
    with and without "include child organizational units".

.DESCRIPTION
    Diagnostic helper for TS-KSC-003 (read-only). For the given OU it lists every enabled
    computer account in the OU subtree, the OU that directly contains it, and whether an
    exact-OU rule (OneLevel) and an include-child-OUs rule (Subtree) would match it.
    Compare the result with the active profiles shown for each device in KSC.

.PARAMETER OrganizationalUnit
    Distinguished name of the OU used in the activation rule.

.EXAMPLE
    .\Get-KscOuRuleCoverage.ps1 -OrganizationalUnit 'OU=Finance,OU=HQ,DC=corp,DC=example,DC=com'

.NOTES
    Ticket: TS-KSC-003. Validation status: static review.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$OrganizationalUnit
)

#Requires -Modules ActiveDirectory
$ErrorActionPreference = 'Stop'

$oneLevel = Get-ADComputer -SearchBase $OrganizationalUnit -SearchScope OneLevel -Filter 'Enabled -eq $true' |
    ForEach-Object DistinguishedName
$subtree = Get-ADComputer -SearchBase $OrganizationalUnit -SearchScope Subtree -Filter 'Enabled -eq $true' `
    -Properties LastLogonDate, OperatingSystem

$report = foreach ($c in $subtree) {
    $parent = $c.DistinguishedName -replace '^CN=[^,]+,', ''
    [pscustomobject]@{
        Computer          = $c.Name
        ParentOU          = $parent
        ExactOuRule       = $oneLevel -contains $c.DistinguishedName
        IncludeChildRule  = $true
        OperatingSystem   = $c.OperatingSystem
        LastLogonDate     = $c.LastLogonDate
    }
}
$report | Sort-Object ParentOU, Computer | Format-Table -AutoSize | Out-String -Width 200 | Write-Output

$missed = @($report | Where-Object { -not $_.ExactOuRule })
if ($missed.Count) {
    Write-Warning ("{0} computer(s) are in child OUs and are NOT matched by an exact-OU rule: {1}" -f $missed.Count, ($missed.Computer -join ', '))
}
