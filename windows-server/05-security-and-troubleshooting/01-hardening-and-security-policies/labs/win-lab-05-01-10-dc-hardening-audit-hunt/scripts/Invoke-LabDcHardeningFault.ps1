#Requires -RunAsAdministrator
#Requires -Modules ActiveDirectory, GroupPolicy
<#
.SYNOPSIS
    ANSWER KEY - DSRM/LAPS baseline and six injected DC hardening regressions for win-lab-05-01-10. Run on DC01.
.DESCRIPTION
    -Baseline : GPO 'SEC - LAPS DCs' on OU=Domain Controllers (BackupDirectory 2, ADPasswordEncryptionEnabled 1,
                ADBackupDSRMPassword 1) and LAPS self-permission on that OU.
    F1 adm.backup (Domain Admins) gets 'Do not require Kerberos preauthentication'
    F2 PSO 'PSO-LegacyApp' precedence 5, reversible encryption, length 8, applied to Domain Admins
    F3 svc.backup added to Backup Operators
    F4 Inbound firewall rule 'RDP-Vendor' on DC01 allows TCP 3389 from any address
    F5 DC02 LDAPServerIntegrity set to 1 (signing negotiated, not required)
    F6 'SEC - LAPS DCs' ADBackupDSRMPassword set to 0
    Supports -WhatIf. Lab domain only.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [switch] $Baseline,
    [ValidateSet('F1', 'F2', 'F3', 'F4', 'F5', 'F6')] [string[]] $Fault,
    [string] $DcOu = 'OU=Domain Controllers,DC=corp,DC=example,DC=com'
)
$ErrorActionPreference = 'Stop'
$gpo = 'SEC - LAPS DCs'
$lapsKey = 'HKLM\Software\Microsoft\Windows\CurrentVersion\Policies\LAPS'

if ($Baseline -and $PSCmdlet.ShouldProcess($gpo, 'DSRM password backup to AD DS')) {
    Set-LapsADComputerSelfPermission -Identity $DcOu | Out-Null
    if (-not (Get-GPO -Name $gpo -ErrorAction SilentlyContinue)) { New-GPO -Name $gpo | Out-Null; New-GPLink -Name $gpo -Target $DcOu | Out-Null }
    foreach ($v in @{ BackupDirectory = 2; ADPasswordEncryptionEnabled = 1; ADBackupDSRMPassword = 1; PasswordLength = 24 }.GetEnumerator()) {
        Set-GPRegistryValue -Name $gpo -Key $lapsKey -ValueName $v.Key -Type DWord -Value $v.Value | Out-Null
    }
}

foreach ($f in $Fault) {
    if (-not $PSCmdlet.ShouldProcess($f, 'Inject')) { continue }
    switch ($f) {
        'F1' {
            if (-not (Get-ADUser -Filter "SamAccountName -eq 'adm.backup'")) {
                New-ADUser adm.backup -AccountPassword (Read-Host 'Password for adm.backup' -AsSecureString) -Enabled $true
            }
            Add-ADGroupMember 'Domain Admins' -Members adm.backup
            Set-ADAccountControl adm.backup -DoesNotRequirePreAuth $true
        }
        'F2' {
            New-ADFineGrainedPasswordPolicy -Name PSO-LegacyApp -Precedence 5 -MinPasswordLength 8 -ReversibleEncryptionEnabled $true `
                -ComplexityEnabled $false -LockoutThreshold 0 -PasswordHistoryCount 0
            Add-ADFineGrainedPasswordPolicySubject PSO-LegacyApp -Subjects 'Domain Admins'
        }
        'F3' {
            if (-not (Get-ADUser -Filter "SamAccountName -eq 'svc.backup'")) {
                New-ADUser svc.backup -AccountPassword (Read-Host 'Password for svc.backup' -AsSecureString) -Enabled $true
            }
            Add-ADGroupMember 'Backup Operators' -Members svc.backup
        }
        'F4' { New-NetFirewallRule -Name RDP-Vendor -DisplayName 'RDP-Vendor' -Direction Inbound -Protocol TCP -LocalPort 3389 -Action Allow -RemoteAddress Any | Out-Null }
        'F5' { Invoke-Command -ComputerName DC02 { Set-ItemProperty HKLM:\SYSTEM\CurrentControlSet\Services\NTDS\Parameters -Name LDAPServerIntegrity -Value 1 } }
        'F6' { Set-GPRegistryValue -Name $gpo -Key $lapsKey -ValueName ADBackupDSRMPassword -Type DWord -Value 0 | Out-Null }
    }
    Write-Output "Injected $f"
}
