<#
.SYNOPSIS
    Reconciles an HR CSV feed with AD: joiners, movers and leavers, following the AGDLP role-group model.

.DESCRIPTION
    Implements Tasks 2-4 of lab win-lab-02-02-02-identity-lifecycle-automation. For every row of the feed:
      Joiner (Status Active, no AD account)  : New-ADUser in OU=<Department>,OU=Users,OU=Corp, title, manager,
                                              employeeID, role group GG-<Department>-Users, change password at
                                              next logon, AccountExpirationDate = ContractEnd (+1 day) if set
      Mover  (department/title/manager differ): moves the user to the new department OU, swaps role groups
                                              (only GG-*-Users role groups are managed), updates attributes
      Leaver (Status Terminated, enabled)    : disables, scrambles the password, records then removes all group
                                              memberships except Domain Users (info attribute), moves to
                                              OU=Disabled,OU=Corp, stamps the description
    Users present in AD but missing from the feed are reported, never changed (the feed may be incomplete).
    Every change honours -WhatIf; a CSV change log is written to -LogPath.

.PARAMETER FeedPath
    HR feed CSV. Default: hr-feed.csv next to the script.

.PARAMETER BaseOU
    Corp OU. Default OU=Corp,DC=corp,DC=example,DC=com

.PARAMETER LogPath
    Change log CSV. Default .\Lifecycle-<yyyyMMdd-HHmm>.csv

.EXAMPLE
    .\Invoke-LabIdentityLifecycle.ps1 -WhatIf

.NOTES
    Lab: win-lab-02-02-02-identity-lifecycle-automation. Validation status: static review - not executed.
    Initial passwords for joiners are read once with Read-Host -AsSecureString.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateScript({ Test-Path -Path $_ -PathType Leaf })]
    [string]$FeedPath = (Join-Path -Path $PSScriptRoot -ChildPath 'hr-feed.csv'),

    [ValidatePattern('^OU=.+,DC=.+$')]
    [string]$BaseOU = 'OU=Corp,DC=corp,DC=example,DC=com',

    [ValidateNotNullOrEmpty()]
    [string]$LogPath = (Join-Path -Path (Get-Location) -ChildPath ('Lifecycle-{0:yyyyMMdd-HHmm}.csv' -f (Get-Date)))
)

$ErrorActionPreference = 'Stop'
Import-Module ActiveDirectory
$domainDns = (Get-ADDomain).DNSRoot
$disabledOU = "OU=Disabled,$BaseOU"
$log = [System.Collections.Generic.List[object]]::new()
function Write-ChangeLog ([string]$Sam, [string]$Action, [string]$Detail) {
    $log.Add([pscustomobject]@{ Time = Get-Date -Format s; SamAccountName = $Sam; Action = $Action; Detail = $Detail; WhatIf = [bool]$WhatIfPreference })
}
function New-RandomSecureString {
    $bytes = [byte[]]::new(24); [System.Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
    $s = [securestring]::new()
    foreach ($c in ([Convert]::ToBase64String($bytes) + 'a1!').ToCharArray()) { $s.AppendChar($c) }
    $s.MakeReadOnly(); $s
}

if (-not (Get-ADOrganizationalUnit -Filter "DistinguishedName -eq '$disabledOU'") -and $PSCmdlet.ShouldProcess($disabledOU, 'Create OU')) {
    New-ADOrganizationalUnit -Name Disabled -Path $BaseOU -Description 'Leavers awaiting deletion (retention 90 days)'
}

$feed = Import-Csv -Path $FeedPath
$initialPw = $null
$props = 'Department', 'Title', 'Manager', 'EmployeeID', 'Enabled', 'MemberOf', 'DistinguishedName'

foreach ($r in $feed) {
    $sam = $r.SamAccountName
    $ou = "OU=$($r.Department),OU=Users,$BaseOU"
    $roleGroup = "GG-$($r.Department)-Users"
    $mgr = if ($r.ManagerSam) { (Get-ADUser -Identity $r.ManagerSam).DistinguishedName } else { $null }
    $u = Get-ADUser -Filter "SamAccountName -eq '$sam'" -Properties $props

    if ($r.Status -eq 'Active' -and -not $u) {
        if ($PSCmdlet.ShouldProcess($sam, "JOINER: create in $ou, add $roleGroup")) {
            if (-not $initialPw) { $initialPw = Read-Host -Prompt 'Initial password for joiners (must change at logon)' -AsSecureString }
            $p = @{ Name = "$($r.GivenName) $($r.Surname)"; GivenName = $r.GivenName; Surname = $r.Surname
                SamAccountName = $sam; UserPrincipalName = "$sam@$domainDns"; Path = $ou; Department = $r.Department
                Title = $r.Title; EmployeeID = $r.EmployeeId; AccountPassword = $initialPw; Enabled = $true
                ChangePasswordAtLogon = $true }
            if ($mgr) { $p.Manager = $mgr }
            if ($r.ContractEnd) { $p.AccountExpirationDate = ([datetime]$r.ContractEnd).AddDays(1) }
            New-ADUser @p
            Add-ADGroupMember -Identity $roleGroup -Members $sam
        }
        Write-ChangeLog $sam 'Joiner' "$ou; $roleGroup; expires=$($r.ContractEnd)"
    }
    elseif ($r.Status -eq 'Active' -and $u) {
        $changes = @()
        if ($u.Department -ne $r.Department) { $changes += "Department $($u.Department)->$($r.Department)" }
        if ($u.Title -ne $r.Title) { $changes += "Title '$($u.Title)'->'$($r.Title)'" }
        if ([string]$u.Manager -ne [string]$mgr) { $changes += 'Manager' }
        if ($changes -and $PSCmdlet.ShouldProcess($sam, "MOVER: $($changes -join '; ')")) {
            $set = @{ Identity = $u; Department = $r.Department; Title = $r.Title }
            if ($mgr) { $set.Manager = $mgr } else { $set.Clear = 'manager' }
            Set-ADUser @set
            if ($u.Department -ne $r.Department) {
                Move-ADObject -Identity $u.DistinguishedName -TargetPath $ou
                foreach ($g in $u.MemberOf | Where-Object { $_ -match '^CN=GG-[^,]+-Users,' }) {
                    Remove-ADGroupMember -Identity $g -Members $sam -Confirm:$false
                }
                Add-ADGroupMember -Identity $roleGroup -Members $sam
            }
        }
        if ($changes) { Write-ChangeLog $sam 'Mover' ($changes -join '; ') }
        if (-not $u.Enabled) { Write-ChangeLog $sam 'Review' 'Active in HR but disabled in AD - rehire? not changed automatically' }
    }
    elseif ($r.Status -eq 'Terminated' -and $u -and $u.Enabled) {
        $groups = @($u.MemberOf)
        if ($PSCmdlet.ShouldProcess($sam, "LEAVER: disable, scramble password, remove $($groups.Count) group(s), move to $disabledOU")) {
            Disable-ADAccount -Identity $u
            Set-ADAccountPassword -Identity $u -Reset -NewPassword (New-RandomSecureString)
            Set-ADUser -Identity $u -Description ("Leaver {0:yyyy-MM-dd} (HR {1})" -f (Get-Date), $r.EmployeeId) `
                -Replace @{ info = "Groups at leave: " + (($groups | ForEach-Object { ($_ -split ',')[0] -replace '^CN=' }) -join ';') } -Clear manager
            foreach ($g in $groups) { Remove-ADGroupMember -Identity $g -Members $sam -Confirm:$false }
            Move-ADObject -Identity $u.DistinguishedName -TargetPath $disabledOU
        }
        Write-ChangeLog $sam 'Leaver' "groups removed: $($groups.Count)"
    }
}

$known = $feed.SamAccountName
Get-ADUser -SearchBase "OU=Users,$BaseOU" -Filter 'Enabled -eq $true' | Where-Object SamAccountName -NotIn $known |
    ForEach-Object { Write-ChangeLog $_.SamAccountName 'Orphan' 'Enabled in AD, not in HR feed - review, not changed' }

$log | Export-Csv -Path $LogPath -NoTypeInformation -WhatIf:$false
$log | Format-Table -AutoSize
Write-Output "Change log: $LogPath"
