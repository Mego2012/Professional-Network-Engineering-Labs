<#
.SYNOPSIS
    Security+ lab 03-09: export users, group memberships and gMSAs from Active Directory to the JSON format read by
    identity_review.py. Read-only; run as any domain user with RSAT AD PowerShell.
#>
[CmdletBinding()]
param(
    [string]$OutFile = '.\ad-export.json',
    [string]$BaselineFile = '.\role-baseline.json'          # { "Role": ["Group", ...], ... }
)
Import-Module ActiveDirectory

$groups = @{}
Get-ADGroup -Filter * | ForEach-Object {
    $groups[$_.Name] = @(Get-ADGroupMember $_ | ForEach-Object { $_.SamAccountName })
}

$users = Get-ADUser -Filter * -Properties Title, LastLogonDate, PasswordLastSet, PasswordNeverExpires, ServicePrincipalName, AdminCount |
    ForEach-Object {
        [ordered]@{
            sam               = $_.SamAccountName
            title             = $_.Title
            enabled           = $_.Enabled
            last_logon        = if ($_.LastLogonDate) { $_.LastLogonDate.ToString('yyyy-MM-dd') } else { '1970-01-01' }
            pwd_last_set      = if ($_.PasswordLastSet) { $_.PasswordLastSet.ToString('yyyy-MM-dd') } else { '1970-01-01' }
            pwd_never_expires = $_.PasswordNeverExpires
            spn               = @($_.ServicePrincipalName)
            admin_account     = ($_.SamAccountName -like 'adm-*')
        }
    }

$gmsa = Get-ADServiceAccount -Filter * -Properties PrincipalsAllowedToRetrieveManagedPassword, HostComputers | ForEach-Object {
    [ordered]@{
        sam                 = $_.SamAccountName
        allowed_hosts_group = ($_.PrincipalsAllowedToRetrieveManagedPassword | Select-Object -First 1 | Get-ADObject).Name
        used_on             = @($_.HostComputers | ForEach-Object { (Get-ADComputer $_).Name })
    }
}

[ordered]@{
    export_date   = (Get-Date).ToString('yyyy-MM-dd')
    groups        = $groups
    users         = @($users)
    gmsa          = @($gmsa)
    role_baseline = Get-Content $BaselineFile -Raw | ConvertFrom-Json
} | ConvertTo-Json -Depth 5 | Set-Content -Encoding utf8 $OutFile
Write-Output "Exported $(@($users).Count) users and $($groups.Count) groups to $OutFile"
