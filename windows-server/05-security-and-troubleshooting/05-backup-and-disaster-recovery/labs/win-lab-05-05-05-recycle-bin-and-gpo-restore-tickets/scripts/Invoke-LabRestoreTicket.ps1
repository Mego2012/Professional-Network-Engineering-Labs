#Requires -RunAsAdministrator
#Requires -Modules ActiveDirectory, GroupPolicy
<#
.SYNOPSIS
    win-lab-05-05-05 - seeds test data and backups, then injects the four restore tickets (ANSWER KEY). Run on DC01.
.DESCRIPTION
    -Seed : OU=Finance with OU=Finance\Users (20 users fin.u01..u20), group GG-Finance-Approvers (10 members),
            GPO 'Finance - Drive Maps' linked to OU=Finance and backed up to E:\GPOBackup,
            logon script finance.cmd in NETLOGON, Windows Server Backup of the SYSVOL scripts folder to E:.
    T1 Delete OU=Finance subtree (protection removed first)          - restore order parent -> children
    T2 Delete GG-Finance-Approvers                                    - linked attribute 'member' comes back with it
    T3 Remove-GPO 'Finance - Drive Maps'                              - restore with same GUID, links missing
    T4 Delete all files in the NETLOGON scripts folder (replicates)  - restore files from backup
    Supports -WhatIf. Lab domain only.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [switch] $Seed,
    [ValidateSet('T1', 'T2', 'T3', 'T4')] [string[]] $Ticket
)
$ErrorActionPreference = 'Stop'
$dn = (Get-ADDomain).DistinguishedName
$dns = (Get-ADDomain).DNSRoot
$fin = "OU=Finance,$dn"
$scripts = "C:\Windows\SYSVOL\domain\scripts"

if ($Seed -and $PSCmdlet.ShouldProcess($fin, 'Seed data and backups')) {
    New-ADOrganizationalUnit Finance -Path $dn
    New-ADOrganizationalUnit Users -Path $fin
    $pw = Read-Host 'Initial password for the 20 lab users' -AsSecureString
    1..20 | ForEach-Object { New-ADUser ('fin.u{0:D2}' -f $_) -Path "OU=Users,$fin" -AccountPassword $pw -Enabled $true -Department Finance }
    New-ADGroup GG-Finance-Approvers -GroupScope Global -Path $fin
    Add-ADGroupMember GG-Finance-Approvers -Members (1..10 | ForEach-Object { 'fin.u{0:D2}' -f $_ })
    New-GPO -Name 'Finance - Drive Maps' | New-GPLink -Target $fin | Out-Null
    New-Item E:\GPOBackup -ItemType Directory -Force | Out-Null
    Backup-GPO -Name 'Finance - Drive Maps' -Path E:\GPOBackup | Out-Null
    Set-Content "$scripts\finance.cmd" '@echo off & net use F: \\SRV01\Finance /persistent:no'
    Get-ADUser -SearchBase "OU=Users,$fin" -Filter * | Set-ADUser -ScriptPath finance.cmd
    wbadmin.exe start backup -backupTarget:E: -include:$scripts -quiet | Out-Null
}

foreach ($t in $Ticket) {
    if (-not $PSCmdlet.ShouldProcess($t, 'Inject')) { continue }
    switch ($t) {
        'T1' {
            Get-ADOrganizationalUnit -SearchBase $fin -Filter * | Set-ADObject -ProtectedFromAccidentalDeletion $false
            Get-ADObject -SearchBase $fin -SearchScope OneLevel -Filter { objectClass -eq 'group' } | Move-ADObject -TargetPath "CN=Users,$dn"
            Remove-ADOrganizationalUnit $fin -Recursive -Confirm:$false
        }
        'T2' {
            $g = Get-ADGroup GG-Finance-Approvers
            Set-ADObject $g -ProtectedFromAccidentalDeletion $false
            Remove-ADGroup $g -Confirm:$false
        }
        'T3' { Remove-GPO -Name 'Finance - Drive Maps' }
        'T4' { Get-ChildItem $scripts -File | Remove-Item -Force; repadmin.exe /syncall /AdeP | Out-Null }
    }
    Write-Output "Injected $t ($dns)"
}
