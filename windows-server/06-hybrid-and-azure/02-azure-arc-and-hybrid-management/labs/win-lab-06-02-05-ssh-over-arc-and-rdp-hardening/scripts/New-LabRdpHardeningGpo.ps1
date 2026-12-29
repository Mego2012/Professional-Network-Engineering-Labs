<#
.SYNOPSIS
    Creates GPO S-RDP-Hardening for member servers: RDP on, NLA, TLS security layer, high encryption, session limits,
    and the target-side setting needed for Restricted Admin / Remote Credential Guard.

.DESCRIPTION
    Task 4 of lab win-lab-06-02-05-ssh-over-arc-and-rdp-hardening. Run on DC01. Policy values are written with
    Set-GPRegistryValue under HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Terminal Services (the keys used by the
    Remote Desktop Session Host administrative templates):
        fDenyTSConnections    = 0          allow connections
        UserAuthentication    = 1          require NLA
        SecurityLayer         = 2          SSL (TLS)
        MinEncryptionLevel    = 3          high
        MaxDisconnectionTime  = 3600000    end disconnected sessions after 1 hour (ms)
        MaxIdleTime           = 7200000    disconnect idle sessions after 2 hours (ms)
    DisableRestrictedAdmin = 0 (HKLM\System\CurrentControlSet\Control\Lsa) is not an administrative template setting,
    so it is delivered as a registry preference (Update).
    User rights (Allow/Deny log on through Remote Desktop Services) are set in the GUI - see the lab README.

.PARAMETER TargetOu
    Default OU=Servers,OU=Corp,DC=corp,DC=example,DC=com.

.EXAMPLE
    .\New-LabRdpHardeningGpo.ps1 -WhatIf

.NOTES
    Lab: win-lab-06-02-05-ssh-over-arc-and-rdp-hardening. Validation status: static review - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateNotNullOrEmpty()]
    [string]$TargetOu = 'OU=Servers,OU=Corp,DC=corp,DC=example,DC=com',

    [ValidateNotNullOrEmpty()]
    [string]$GpoName = 'S-RDP-Hardening'
)

$ErrorActionPreference = 'Stop'
Import-Module GroupPolicy

if ($PSCmdlet.ShouldProcess($GpoName, "Create and link to $TargetOu")) {
    $gpo = Get-GPO -Name $GpoName -ErrorAction SilentlyContinue
    if (-not $gpo) { $gpo = New-GPO -Name $GpoName -Comment 'Lab 06-02-05 RDP hardening' }
    if ((Get-GPInheritance -Target $TargetOu).GpoLinks.DisplayName -notcontains $GpoName) { $null = New-GPLink -Name $GpoName -Target $TargetOu }
    $gpo.GpoStatus = 'UserSettingsDisabled'
}

$ts = 'HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Terminal Services'
$values = [ordered]@{
    fDenyTSConnections   = 0
    UserAuthentication   = 1
    SecurityLayer        = 2
    MinEncryptionLevel   = 3
    MaxDisconnectionTime = 3600000
    MaxIdleTime          = 7200000
}
foreach ($v in $values.GetEnumerator()) {
    if ($PSCmdlet.ShouldProcess("$ts\$($v.Key)", "Set $($v.Value)")) {
        $null = Set-GPRegistryValue -Name $GpoName -Key $ts -ValueName $v.Key -Type DWord -Value $v.Value
    }
}
if ($PSCmdlet.ShouldProcess('Lsa\DisableRestrictedAdmin', 'Registry preference = 0 (allow Restricted Admin / Remote Credential Guard)')) {
    $null = Set-GPPrefRegistryValue -Name $GpoName -Context Computer -Key 'HKLM\System\CurrentControlSet\Control\Lsa' `
        -ValueName DisableRestrictedAdmin -Type DWord -Value 0 -Action Update
}
Get-GPRegistryValue -Name $GpoName -Key $ts | Select-Object ValueName, Value
