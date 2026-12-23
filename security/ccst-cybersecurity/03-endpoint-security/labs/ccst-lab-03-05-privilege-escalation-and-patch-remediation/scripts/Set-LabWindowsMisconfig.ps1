<#
.SYNOPSIS
    Plant Windows privilege-escalation misconfigurations on a LAB VM (lab 03-05). Use -Undo to remove.
.DESCRIPTION
    - Creates C:\Lab Apps\Updater Service\ with Users:Modify and registers a service with an
      UNQUOTED path containing spaces (the service binary is cmd.exe copied there; it is never started).
    - Sets AlwaysInstallElevated = 1 in HKLM and HKCU.
    - Adds the local user 'helpdesk' to Administrators.
    Never run this on a real or shared computer.
.EXAMPLE
    .\Set-LabWindowsMisconfig.ps1 -WhatIf
    .\Set-LabWindowsMisconfig.ps1 -Undo
#>
[CmdletBinding(SupportsShouldProcess)]
param([switch]$Undo)

$dir = 'C:\Lab Apps\Updater Service'
$svc = 'LabUpdaterSvc'
$hklm = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Installer'
$hkcu = 'HKCU:\SOFTWARE\Policies\Microsoft\Windows\Installer'

if ($Undo) {
    if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Remove planted misconfigurations')) {
        sc.exe delete $svc | Out-Null
        Remove-Item -LiteralPath 'C:\Lab Apps' -Recurse -Force -ErrorAction SilentlyContinue
        Remove-ItemProperty -Path $hklm, $hkcu -Name AlwaysInstallElevated -ErrorAction SilentlyContinue
        Remove-LocalGroupMember -Group Administrators -Member helpdesk -ErrorAction SilentlyContinue
        Remove-LocalUser -Name helpdesk -ErrorAction SilentlyContinue
        'Removed.'
    }
    return
}

if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Plant misconfigurations')) {
    New-Item -Path $dir -ItemType Directory -Force | Out-Null
    Copy-Item -Path "$env:SystemRoot\System32\cmd.exe" -Destination (Join-Path $dir 'updater.exe')
    icacls 'C:\Lab Apps' /grant 'BUILTIN\Users:(OI)(CI)M' | Out-Null
    # Unquoted path with spaces; start type demand, never started by the lab
    New-Service -Name $svc -BinaryPathName 'C:\Lab Apps\Updater Service\updater.exe' -StartupType Manual -DisplayName 'Lab Updater Service' | Out-Null
    foreach ($k in $hklm, $hkcu) {
        New-Item -Path $k -Force | Out-Null
        New-ItemProperty -Path $k -Name AlwaysInstallElevated -Value 1 -PropertyType DWord -Force | Out-Null
    }
    if (-not (Get-LocalUser -Name helpdesk -ErrorAction SilentlyContinue)) {
        New-LocalUser -Name helpdesk -NoPassword -Description 'Lab 03-05 planted finding' | Out-Null
    }
    Add-LocalGroupMember -Group Administrators -Member helpdesk -ErrorAction SilentlyContinue
    'Planted: unquoted service path + writable folder, AlwaysInstallElevated, extra local admin.'
}
