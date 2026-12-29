#Requires -RunAsAdministrator
#Requires -Modules LAPS, GroupPolicy, ActiveDirectory
<#
.SYNOPSIS
    win-lab-05-01-08 - Windows LAPS for AD DS: schema, self-permission, reader group, GPO with encryption and
    post-authentication actions. Run on DC01 as a member of Schema Admins and Domain Admins.
.DESCRIPTION
    Policy values written (HKLM\Software\Microsoft\Windows\CurrentVersion\Policies\LAPS):
      BackupDirectory 2 (AD DS), PasswordComplexity 4, PasswordLength 20, PasswordAgeDays 30,
      ADPasswordEncryptionEnabled 1, ADPasswordEncryptionPrincipal <domain>\GG-LAPS-Readers,
      PostAuthenticationResetDelay 8 (hours), PostAuthenticationActions 3 (reset password + log off)
    Supports -WhatIf.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string[]] $TargetOu = @('OU=Servers,DC=corp,DC=example,DC=com'),
    [string] $ReaderGroup = 'GG-LAPS-Readers',
    [string] $GpoName = 'SEC - Windows LAPS'
)
$ErrorActionPreference = 'Stop'
$netbios = (Get-ADDomain).NetBIOSName

if ($PSCmdlet.ShouldProcess('AD schema', 'Update-LapsADSchema')) { Update-LapsADSchema -Confirm:$false }

if (-not (Get-ADGroup -Filter "Name -eq '$ReaderGroup'") -and $PSCmdlet.ShouldProcess($ReaderGroup, 'Create group')) {
    New-ADGroup -Name $ReaderGroup -GroupScope Global -Description 'May read and decrypt Windows LAPS passwords'   # default Users container
}

foreach ($ou in $TargetOu) {
    if ($PSCmdlet.ShouldProcess($ou, 'Self-permission and read permission')) {
        Set-LapsADComputerSelfPermission -Identity $ou | Out-Null
        Set-LapsADReadPasswordPermission -Identity $ou -AllowedPrincipals "$netbios\$ReaderGroup" | Out-Null
    }
}

if ($PSCmdlet.ShouldProcess($GpoName, 'Create and link LAPS GPO')) {
    if (-not (Get-GPO -Name $GpoName -ErrorAction SilentlyContinue)) { New-GPO -Name $GpoName | Out-Null }
    $k = 'HKLM\Software\Microsoft\Windows\CurrentVersion\Policies\LAPS'
    $dw = @{ BackupDirectory = 2; PasswordComplexity = 4; PasswordLength = 20; PasswordAgeDays = 30
             ADPasswordEncryptionEnabled = 1; PostAuthenticationResetDelay = 8; PostAuthenticationActions = 3 }
    foreach ($n in $dw.Keys) { Set-GPRegistryValue -Name $GpoName -Key $k -ValueName $n -Type DWord -Value $dw[$n] | Out-Null }
    Set-GPRegistryValue -Name $GpoName -Key $k -ValueName ADPasswordEncryptionPrincipal -Type String -Value "$netbios\$ReaderGroup" | Out-Null
    foreach ($ou in $TargetOu) {
        if (-not ((Get-GPInheritance -Target $ou).GpoLinks.DisplayName -contains $GpoName)) { New-GPLink -Name $GpoName -Target $ou | Out-Null }
    }
}
Get-GPRegistryValue -Name $GpoName -Key 'HKLM\Software\Microsoft\Windows\CurrentVersion\Policies\LAPS' | Select-Object ValueName, Value
