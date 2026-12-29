#Requires -RunAsAdministrator
#Requires -Modules ActiveDirectory
<#
.SYNOPSIS
    ANSWER KEY - seeds data, takes the system state backup and injects the six problems of win-lab-05-05-06 on DC01.
.DESCRIPTION
    -Seed : OU=Legal (15 users legal.u01..u15), OU=Sales (10 users with department/manager), group GG-Legal-Approvers
            in CN=Users with all Legal users, user hr.alex in CN=Users; system state backup to E:.
    F1 OU=Legal deleted recursively while the Recycle Bin is disabled (objects become tombstones)
    F2 (consequence of F1) GG-Legal-Approvers loses its members - group lives outside the restored subtree
    F3 All OU=Sales users: department 'TEMP', manager cleared
    F4 DSRM password set to an unknown value (synced from a throwaway account, then the account is deleted)
    F5 Recycle Bin enabled, then hr.alex deleted
    F6 DC02: inbound replication disabled
    Supports -WhatIf. Lab forest only.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [switch] $Seed,
    [ValidateSet('F1', 'F3', 'F4', 'F5', 'F6')] [string[]] $Fault
)
$ErrorActionPreference = 'Stop'
$dn = (Get-ADDomain).DistinguishedName

if ($Seed -and $PSCmdlet.ShouldProcess($dn, 'Seed data and system state backup')) {
    if ((Get-ADOptionalFeature -Filter "Name -eq 'Recycle Bin Feature'").EnabledScopes) { throw 'Recycle Bin already enabled - use a forest/checkpoint without it.' }
    $pw = Read-Host 'Initial password for lab users' -AsSecureString
    New-ADOrganizationalUnit Legal -Path $dn; New-ADOrganizationalUnit Sales -Path $dn
    1..15 | ForEach-Object { New-ADUser ('legal.u{0:D2}' -f $_) -Path "OU=Legal,$dn" -AccountPassword $pw -Enabled $true -Department Legal }
    New-ADUser sales.mgr -Path "OU=Sales,$dn" -AccountPassword $pw -Enabled $true -Department Sales
    1..10 | ForEach-Object { New-ADUser ('sales.u{0:D2}' -f $_) -Path "OU=Sales,$dn" -AccountPassword $pw -Enabled $true -Department Sales -Manager sales.mgr }
    New-ADGroup GG-Legal-Approvers -GroupScope Global -Path "CN=Users,$dn"
    Add-ADGroupMember GG-Legal-Approvers -Members (Get-ADUser -SearchBase "OU=Legal,$dn" -Filter *)
    New-ADUser hr.alex -Path "CN=Users,$dn" -AccountPassword $pw -Enabled $true -Department HR
    repadmin.exe /syncall /AdeP | Out-Null
    wbadmin.exe start systemstatebackup -backupTarget:E: -quiet | Out-Null
}

foreach ($f in $Fault) {
    if (-not $PSCmdlet.ShouldProcess($f, 'Inject')) { continue }
    switch ($f) {
        'F1' {
            Get-ADOrganizationalUnit -SearchBase "OU=Legal,$dn" -Filter * | Set-ADObject -ProtectedFromAccidentalDeletion $false
            Remove-ADOrganizationalUnit "OU=Legal,$dn" -Recursive -Confirm:$false
        }
        'F3' { Get-ADUser -SearchBase "OU=Sales,$dn" -Filter "SamAccountName -ne 'sales.mgr'" | Set-ADUser -Department TEMP -Clear manager }
        'F4' {
            New-ADUser svc.dsrmtmp -AccountPassword (Read-Host 'Throwaway password (partner only)' -AsSecureString) -Enabled $true
            ntdsutil.exe 'set dsrm password' 'sync from domain account svc.dsrmtmp' q q | Out-Null
            Remove-ADUser svc.dsrmtmp -Confirm:$false
        }
        'F5' {
            Enable-ADOptionalFeature 'Recycle Bin Feature' -Scope ForestOrConfigurationSet -Target (Get-ADForest).Name -Confirm:$false
            Remove-ADUser hr.alex -Confirm:$false
        }
        'F6' { repadmin.exe /options DC02 +DISABLE_INBOUND_REPL | Out-Null }
    }
    Write-Output "Injected $f"
}
