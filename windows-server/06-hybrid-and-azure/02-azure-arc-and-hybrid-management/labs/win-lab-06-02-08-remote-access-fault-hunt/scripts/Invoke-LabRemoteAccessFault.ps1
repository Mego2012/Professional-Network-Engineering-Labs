<#
.SYNOPSIS
    Injects (or restores) the SSH/RDP faults of the remote access fault hunt on SRV-ARC01. FOR THE PARTNER / INSTRUCTOR.

.DESCRIPTION
    Lab win-lab-06-02-08-remote-access-fault-hunt. Run elevated on SRV-ARC01. Before the first fault, the script saves
    sshd_config, the RDP registry values, the firewall address filters and the agent's incoming-ports setting to
    C:\LabFaults\baseline.json (+ sshd_config.baseline). -Restore puts everything back and restarts the services.
      F1  administrators_authorized_keys readable by Authenticated Users      -> admin key ignored
      F2  Subsystem powershell path with a space (c:/program files/...)       -> PowerShell over SSH fails
      F3  DefaultShell points to a misspelled executable                      -> interactive SSH closes at once
      F4  RDP PortNumber 3390 (firewall still allows 3389)                     -> RDP connection fails
      F5  Remote Desktop firewall rules scoped to 10.0.200.0/24               -> RDP times out from the LAN
      F6  azcmagent incomingconnections.ports 6516 (WAC only)                 -> az ssh arc refused

.PARAMETER Fault
    One or more of F1..F6.

.PARAMETER Restore
    Restore the saved baseline (ignores -Fault).

.EXAMPLE
    .\Invoke-LabRemoteAccessFault.ps1 -Fault F1, F4 -WhatIf

.NOTES
    Lab: win-lab-06-02-08-remote-access-fault-hunt. Validation status: static review - not executed. Lab systems only.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateSet('F1', 'F2', 'F3', 'F4', 'F5', 'F6')]
    [string[]]$Fault,

    [switch]$Restore
)

$ErrorActionPreference = 'Stop'
$dir = 'C:\LabFaults'
$null = New-Item -ItemType Directory -Path $dir -Force
$sshdConfig = Join-Path $env:ProgramData 'ssh\sshd_config'
$adminKeys = Join-Path $env:ProgramData 'ssh\administrators_authorized_keys'
$rdpTcp = 'HKLM:\System\CurrentControlSet\Control\Terminal Server\WinStations\RDP-Tcp'
$agent = Join-Path $env:ProgramFiles 'AzureConnectedMachineAgent\azcmagent.exe'
$baseline = Join-Path $dir 'baseline.json'

if (-not (Test-Path $baseline) -and -not $Restore) {
    Copy-Item $sshdConfig (Join-Path $dir 'sshd_config.baseline')
    @{
        DefaultShell = (Get-ItemProperty HKLM:\SOFTWARE\OpenSSH -Name DefaultShell -ErrorAction SilentlyContinue).DefaultShell
        PortNumber   = (Get-ItemProperty $rdpTcp -Name PortNumber).PortNumber
        RdpScope     = @((Get-NetFirewallRule -DisplayGroup 'Remote Desktop' | Get-NetFirewallAddressFilter).RemoteAddress | Select-Object -Unique)
    } | ConvertTo-Json | Set-Content $baseline
}

if ($Restore) {
    $b = Get-Content $baseline -Raw | ConvertFrom-Json
    if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Restore SSH/RDP/agent baseline')) {
        Copy-Item (Join-Path $dir 'sshd_config.baseline') $sshdConfig -Force
        icacls.exe $adminKeys /inheritance:r /grant '*S-1-5-32-544:F' /grant '*S-1-5-18:F' /remove '*S-1-5-11' | Out-Null
        if ($b.DefaultShell) { Set-ItemProperty HKLM:\SOFTWARE\OpenSSH -Name DefaultShell -Value $b.DefaultShell }
        Set-ItemProperty $rdpTcp -Name PortNumber -Value ([int]$b.PortNumber)
        Get-NetFirewallRule -DisplayGroup 'Remote Desktop' | Set-NetFirewallRule -RemoteAddress $b.RdpScope
        if (Test-Path $agent) { & $agent config clear incomingconnections.ports }
        Restart-Service sshd
        Restart-Service TermService -Force
    }
    return
}

foreach ($f in $Fault) {
    if (-not $PSCmdlet.ShouldProcess($f, 'Inject fault')) { continue }
    switch ($f) {
        'F1' { icacls.exe $adminKeys /grant '*S-1-5-11:R' | Out-Null }
        'F2' {
            (Get-Content $sshdConfig) -replace '^Subsystem\s+powershell\s.*$', 'Subsystem powershell c:/program files/powershell/7/pwsh.exe -sshs -nologo' |
                Set-Content $sshdConfig -Encoding ascii
            Restart-Service sshd
        }
        'F3' { Set-ItemProperty HKLM:\SOFTWARE\OpenSSH -Name DefaultShell -Value 'C:\Windows\System32\WindowsPowerShell\v1.0\powershel.exe' }
        'F4' { Set-ItemProperty $rdpTcp -Name PortNumber -Value 3390; Restart-Service TermService -Force }
        'F5' { Get-NetFirewallRule -DisplayGroup 'Remote Desktop' | Set-NetFirewallRule -RemoteAddress 10.0.200.0/24 }
        'F6' { if (Test-Path $agent) { & $agent config set incomingconnections.ports 6516 } else { Write-Warning 'Arc agent not installed - F6 skipped.' } }
    }
    Write-Output "$f injected."
}
