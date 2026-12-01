<#
.SYNOPSIS
    Bulk-creates lab users from a CSV file into department OUs and role groups.

.DESCRIPTION
    Implements Task 2 of lab win-lab-02-02-ou-delegation-gmsa. Run on DC01 as a Domain
    Admin after New-LabOUStructure.ps1. For each CSV row (GivenName, Surname,
    SamAccountName, Department, Title) the script:
      * creates the user in OU=<Department>,OU=Users,OU=Corp,<domain>
      * sets UPN <sam>@corp.example.com, enables the account and forces a password
        change at first logon
      * adds the user to global group GG-<Department>-Users (created by
        New-LabGroupModel.ps1; missing groups are reported, not created)
    One initial password is requested once as a SecureString; users must change it.

.PARAMETER CsvPath
    Path of the CSV file (default .\lab-users.csv next to the script).

.PARAMETER DomainDN
    Domain distinguished name.

.PARAMETER UpnSuffix
    UPN suffix for new users.

.EXAMPLE
    .\Import-LabUser.ps1 -WhatIf

.EXAMPLE
    .\Import-LabUser.ps1 -CsvPath .\lab-users.csv

.NOTES
    Lab: win-lab-02-02-ou-delegation-gmsa. Validation status: static review.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateScript({ Test-Path -Path $_ -PathType Leaf })]
    [string]$CsvPath = (Join-Path $PSScriptRoot 'lab-users.csv'),

    [ValidatePattern('^DC=[^,]+(,DC=[^,]+)+$')]
    [string]$DomainDN = 'DC=corp,DC=example,DC=com',

    [ValidatePattern('^([a-z0-9-]+\.)+[a-z]{2,}$')]
    [string]$UpnSuffix = 'corp.example.com'
)

#Requires -Modules ActiveDirectory
$ErrorActionPreference = 'Stop'

$rows = Import-Csv -Path $CsvPath
$required = 'GivenName', 'Surname', 'SamAccountName', 'Department'
$missingCols = $required | Where-Object { $_ -notin $rows[0].PSObject.Properties.Name }
if ($missingCols) { throw "CSV is missing column(s): $($missingCols -join ', ')" }

$initial = $null
foreach ($row in $rows) {
    $sam = $row.SamAccountName.Trim()
    $ou = "OU=$($row.Department),OU=Users,OU=Corp,$DomainDN"
    if (Get-ADUser -Filter "SamAccountName -eq '$sam'") {
        Write-Verbose "User $sam exists - skipped."
        continue
    }
    if ($PSCmdlet.ShouldProcess("$sam -> $ou", 'Create user')) {
        if (-not $initial) {
            $initial = Read-Host -Prompt 'Initial password for all imported users (must be changed at logon)' -AsSecureString
        }
        $params = @{
            Name                  = "$($row.GivenName) $($row.Surname)"
            GivenName             = $row.GivenName
            Surname               = $row.Surname
            DisplayName           = "$($row.GivenName) $($row.Surname)"
            SamAccountName        = $sam
            UserPrincipalName     = "$sam@$UpnSuffix"
            Department            = $row.Department
            Title                 = $row.Title
            Path                  = $ou
            AccountPassword       = $initial
            Enabled               = $true
            ChangePasswordAtLogon = $true
        }
        New-ADUser @params
    }
    $group = "GG-$($row.Department)-Users"
    if (Get-ADGroup -Filter "Name -eq '$group'") {
        if ($PSCmdlet.ShouldProcess($group, "Add member $sam")) {
            Add-ADGroupMember -Identity $group -Members $sam
        }
    }
    else {
        Write-Warning "Group $group not found - run New-LabGroupModel.ps1 first, then re-run this script."
    }
}

Get-ADUser -SearchBase "OU=Users,OU=Corp,$DomainDN" -Filter * -Properties Department |
    Select-Object SamAccountName, Department, @{ Name = 'OU'; Expression = { ($_.DistinguishedName -split ',', 2)[1] } }
