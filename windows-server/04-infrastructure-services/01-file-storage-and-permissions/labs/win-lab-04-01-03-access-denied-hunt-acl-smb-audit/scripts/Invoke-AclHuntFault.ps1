#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Injects the six faults of lab 04-01-03 (ANSWER KEY - instructor use only).

.DESCRIPTION
    Only faults that belong to the local computer are applied:
      1 SRV-FS01 Alpha: inheritance removed (icacls /inheritance:r) and only Administrators/SYSTEM re-granted.
      2 SRV-FS01 Beta : a temporary local account becomes owner and sole ACE, Administrators removed, account deleted
                        -> orphaned SID owner, even administrators get Access Denied.
      3 DC01     G-Reporting removed from DL-Projects-Read (AGDLP chain broken for svc-report).
      4 SRV-FS01 Share permission: Authenticated Users replaced by DL-Projects-Modify (Change).
      5 SRV-FS01 Projects share requires encryption and the server rejects unencrypted access
                 (the legacy job on LNX01 is pinned to SMB 2.1, which cannot encrypt).
      6 SRV-FS01 File System / File Share / Detailed File Share auditing disabled.

.PARAMETER Fault
    1-6 or All (default).

.PARAMETER Root
    Share folder (default E:\Projects).

.EXAMPLE
    .\Invoke-AclHuntFault.ps1 -Fault All -WhatIf

.NOTES
    Lab: win-lab-04-01-03-access-denied-hunt-acl-smb-audit. Static review only - not executed on an emulator.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateSet('1', '2', '3', '4', '5', '6', 'All')]
    [string]$Fault = 'All',
    [string]$Root = 'E:\Projects'
)

$ErrorActionPreference = 'Stop'
$owner = @{ '1' = 'SRV-FS01'; '2' = 'SRV-FS01'; '3' = 'DC01'; '4' = 'SRV-FS01'; '5' = 'SRV-FS01'; '6' = 'SRV-FS01' }
$list = if ($Fault -eq 'All') { $owner.Keys | Sort-Object } else { @($Fault) }

foreach ($f in $list) {
    if ($owner[$f] -ne $env:COMPUTERNAME) { Write-Verbose "Fault $f belongs to $($owner[$f]) - skipped"; continue }
    switch ($f) {
        '1' {
            if ($PSCmdlet.ShouldProcess("$Root\Alpha", 'Fault 1: remove inheritance, keep admins only')) {
                & icacls.exe "$Root\Alpha" /inheritance:r /grant:r 'SYSTEM:(OI)(CI)F' 'BUILTIN\Administrators:(OI)(CI)F' | Out-Null
            }
        }
        '2' {
            if ($PSCmdlet.ShouldProcess("$Root\Beta", 'Fault 2: orphaned owner, admins removed')) {
                $name = 'tmp-migrate'
                New-LocalUser -Name $name -NoPassword -Description 'Lab 04-01-03 fault 2 - deleted again below' | Out-Null
                & icacls.exe "$Root\Beta" /setowner $name /T /C | Out-Null
                & icacls.exe "$Root\Beta" /inheritance:r /grant:r "${name}:(OI)(CI)F" /T /C | Out-Null
                Remove-LocalUser -Name $name
            }
        }
        '3' {
            Import-Module ActiveDirectory
            if ($PSCmdlet.ShouldProcess('DL-Projects-Read', 'Fault 3: remove member G-Reporting')) {
                Remove-ADGroupMember -Identity 'DL-Projects-Read' -Members 'G-Reporting' -Confirm:$false
            }
        }
        '4' {
            if ($PSCmdlet.ShouldProcess('Projects', 'Fault 4: share permission only for DL-Projects-Modify')) {
                Revoke-SmbShareAccess -Name 'Projects' -AccountName 'NT AUTHORITY\Authenticated Users' -Force | Out-Null
                Grant-SmbShareAccess -Name 'Projects' -AccountName "$env:USERDOMAIN\DL-Projects-Modify" -AccessRight Change -Force | Out-Null
            }
        }
        '5' {
            if ($PSCmdlet.ShouldProcess('Projects', 'Fault 5: EncryptData + RejectUnencryptedAccess')) {
                Set-SmbShare -Name 'Projects' -EncryptData $true -Force
                Set-SmbServerConfiguration -RejectUnencryptedAccess $true -Force
            }
        }
        '6' {
            if ($PSCmdlet.ShouldProcess('Audit policy', 'Fault 6: disable file auditing')) {
                & auditpol.exe /set /subcategory:"File System" /success:disable /failure:disable | Out-Null
                & auditpol.exe /set /subcategory:"File Share" /success:disable /failure:disable | Out-Null
                & auditpol.exe /set /subcategory:"Detailed File Share" /success:disable /failure:disable | Out-Null
            }
        }
    }
}
Write-Output 'Faults applied for this computer.'
