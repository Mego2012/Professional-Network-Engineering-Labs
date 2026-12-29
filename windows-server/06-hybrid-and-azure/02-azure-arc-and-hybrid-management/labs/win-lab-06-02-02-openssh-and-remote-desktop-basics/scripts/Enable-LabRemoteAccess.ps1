<#
.SYNOPSIS
    Enables OpenSSH server and Remote Desktop on SRV-MGT01 with lab-safe defaults.

.DESCRIPTION
    Tasks 2 and 5 of lab win-lab-06-02-02-openssh-and-remote-desktop-basics. Run elevated on SRV-MGT01 (Windows Server 2025).
    -Component Ssh:
      * installs the OpenSSH.Server capability if it is missing (Windows Server 2019/2022), starts sshd, automatic start
      * scopes the inbound firewall rule OpenSSH-Server-In-TCP to the management subnet
      * adds the support group to the local group 'OpenSSH Users' (exists on Windows Server 2025)
      * sets HKLM:\SOFTWARE\OpenSSH\DefaultShell to Windows PowerShell
      * creates C:\ProgramData\ssh\administrators_authorized_keys (if missing) with the required ACL
    -Component Rdp:
      * fDenyTSConnections = 0, UserAuthentication (NLA) = 1
      * enables and scopes the 'Remote Desktop' firewall rule group
      * adds the support group to 'Remote Desktop Users'

.PARAMETER Component
    Ssh | Rdp.

.PARAMETER ManagementSubnet
    Remote address scope for the firewall rules. Default 10.0.100.0/24.

.PARAMETER SupportGroup
    Domain group granted SSH/RDP. Default CORP\GG-Server-Support.

.EXAMPLE
    .\Enable-LabRemoteAccess.ps1 -Component Ssh -WhatIf

.NOTES
    Lab: win-lab-06-02-02-openssh-and-remote-desktop-basics. Validation status: static review - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateSet('Ssh', 'Rdp')]
    [string]$Component,

    [ValidateNotNullOrEmpty()]
    [string]$ManagementSubnet = '10.0.100.0/24',

    [ValidateNotNullOrEmpty()]
    [string]$SupportGroup = 'CORP\GG-Server-Support'
)

$ErrorActionPreference = 'Stop'

if ($Component -eq 'Ssh') {
    if (-not (Get-Service sshd -ErrorAction SilentlyContinue) -and $PSCmdlet.ShouldProcess('OpenSSH.Server', 'Add Windows capability')) {
        $cap = Get-WindowsCapability -Online -Name 'OpenSSH.Server*' | Select-Object -First 1
        $null = Add-WindowsCapability -Online -Name $cap.Name
    }
    if ($PSCmdlet.ShouldProcess('sshd', 'Set automatic start and start')) {
        Set-Service sshd -StartupType Automatic
        Start-Service sshd       # first start generates host keys and C:\ProgramData\ssh\sshd_config
    }
    if ($PSCmdlet.ShouldProcess('OpenSSH-Server-In-TCP', "Scope to $ManagementSubnet")) {
        Set-NetFirewallRule -Name 'OpenSSH-Server-In-TCP' -RemoteAddress $ManagementSubnet -Enabled True
    }
    if ((Get-LocalGroup -Name 'OpenSSH Users' -ErrorAction SilentlyContinue) -and $PSCmdlet.ShouldProcess('OpenSSH Users', "Add $SupportGroup")) {
        Add-LocalGroupMember -Group 'OpenSSH Users' -Member $SupportGroup -ErrorAction SilentlyContinue
    }
    if ($PSCmdlet.ShouldProcess('HKLM:\SOFTWARE\OpenSSH', 'DefaultShell = Windows PowerShell')) {
        $null = New-ItemProperty -Path 'HKLM:\SOFTWARE\OpenSSH' -Name DefaultShell -PropertyType String -Force `
            -Value "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
    }
    $adminKeys = Join-Path $env:ProgramData 'ssh\administrators_authorized_keys'
    if ($PSCmdlet.ShouldProcess($adminKeys, 'Create file and set ACL Administrators + SYSTEM only')) {
        if (-not (Test-Path $adminKeys)) { $null = New-Item -ItemType File -Path $adminKeys }
        # SIDs avoid localisation problems: S-1-5-32-544 = Administrators, S-1-5-18 = SYSTEM
        icacls.exe $adminKeys /inheritance:r /grant '*S-1-5-32-544:F' /grant '*S-1-5-18:F' | Out-Null
    }
    Get-Service sshd | Select-Object Name, Status, StartType
    Get-NetFirewallRule -Name 'OpenSSH-Server-In-TCP' | Get-NetFirewallAddressFilter | Select-Object RemoteAddress
}

if ($Component -eq 'Rdp') {
    $ts = 'HKLM:\System\CurrentControlSet\Control\Terminal Server'
    if ($PSCmdlet.ShouldProcess($ts, 'Enable RDP with NLA')) {
        Set-ItemProperty -Path $ts -Name fDenyTSConnections -Value 0
        Set-ItemProperty -Path "$ts\WinStations\RDP-Tcp" -Name UserAuthentication -Value 1
    }
    if ($PSCmdlet.ShouldProcess('Remote Desktop firewall group', "Enable and scope to $ManagementSubnet")) {
        # DisplayGroup name is localised; on a non-English OS use the group shown by Get-NetFirewallRule -Name RemoteDesktop*
        Get-NetFirewallRule -DisplayGroup 'Remote Desktop' | Set-NetFirewallRule -Enabled True -RemoteAddress $ManagementSubnet
    }
    if ($PSCmdlet.ShouldProcess('Remote Desktop Users', "Add $SupportGroup")) {
        Add-LocalGroupMember -Group 'Remote Desktop Users' -Member $SupportGroup -ErrorAction SilentlyContinue
    }
    Get-ItemProperty -Path "$ts\WinStations\RDP-Tcp" -Name UserAuthentication, PortNumber | Select-Object UserAuthentication, PortNumber
    Get-LocalGroupMember -Group 'Remote Desktop Users' | Select-Object Name
}
