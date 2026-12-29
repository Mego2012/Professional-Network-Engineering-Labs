<#
.SYNOPSIS
    Read-only SSH/RDP health report for a Windows Server (learner tool).

.DESCRIPTION
    Lab win-lab-06-02-08-remote-access-fault-hunt. Run elevated on SRV-ARC01. Prints one row per check with
    OK / CHECK and the observed value:
      sshd service, sshd -t, effective settings (sshd -T), ACL of administrators_authorized_keys, DefaultShell exists,
      Subsystem path without spaces, listening ports 22 and RDP port, RDP registry values, firewall scopes,
      Remote Desktop Users members, recent OpenSSH and RemoteConnectionManager events, Arc incoming-connection settings.
    Nothing is changed.

.EXAMPLE
    .\Get-LabRemoteAccessReport.ps1 | Format-Table -AutoSize -Wrap

.NOTES
    Lab: win-lab-06-02-08-remote-access-fault-hunt. Validation status: static review - not executed.
#>
[CmdletBinding()]
param()

function Out-Check([string]$Area, [string]$Check, [bool]$Ok, $Value) {
    [pscustomobject]@{ Area = $Area; Check = $Check; Result = if ($Ok) { 'OK' } else { 'CHECK' }; Value = ($Value | Out-String).Trim() }
}

$sshdExe = Join-Path $env:SystemRoot 'System32\OpenSSH\sshd.exe'
$adminKeys = Join-Path $env:ProgramData 'ssh\administrators_authorized_keys'
$rdpTcp = 'HKLM:\System\CurrentControlSet\Control\Terminal Server\WinStations\RDP-Tcp'

# --- SSH ---
$svc = Get-Service sshd -ErrorAction SilentlyContinue
Out-Check SSH 'sshd running' ($svc.Status -eq 'Running') $svc.Status
$test = & $sshdExe -t 2>&1
Out-Check SSH 'sshd -t' ($LASTEXITCODE -eq 0) $(if ($test) { $test } else { 'no errors' })
$eff = & $sshdExe -T 2>$null
$sub = $eff | Select-String -Pattern '^subsystem powershell (.+)$'
$subPath = if ($sub) { ($sub.Matches[0].Groups[1].Value -split ' ')[0] } else { '' }
Out-Check SSH 'powershell subsystem path exists' ($subPath -and (Test-Path $subPath)) $(if ($sub) { $sub.Line } else { '<none>' })
Out-Check SSH 'password authentication' ($eff -contains 'passwordauthentication no') ($eff | Select-String '^passwordauthentication')
Out-Check SSH 'allowgroups' ($true) ($eff | Select-String '^allowgroups')
$acl = (Get-Acl $adminKeys -ErrorAction SilentlyContinue).Access
$extra = $acl | Where-Object { $_.IdentityReference.Translate([Security.Principal.SecurityIdentifier]).Value -notin 'S-1-5-32-544', 'S-1-5-18' }
Out-Check SSH 'admin keys ACL = Administrators + SYSTEM' (-not $extra -and $acl) ($acl | ForEach-Object { "$($_.IdentityReference):$($_.FileSystemRights)" })
$shell = (Get-ItemProperty HKLM:\SOFTWARE\OpenSSH -Name DefaultShell -ErrorAction SilentlyContinue).DefaultShell
Out-Check SSH 'DefaultShell exists' ((-not $shell) -or (Test-Path $shell)) $(if ($shell) { $shell } else { '<default cmd.exe>' })
$fw22 = Get-NetFirewallRule -Name OpenSSH-Server-In-TCP -ErrorAction SilentlyContinue
Out-Check SSH 'firewall 22 scope' ([bool]$fw22) (($fw22 | Get-NetFirewallAddressFilter).RemoteAddress)

# --- RDP ---
$ts = Get-ItemProperty 'HKLM:\System\CurrentControlSet\Control\Terminal Server'
$rdp = Get-ItemProperty $rdpTcp
Out-Check RDP 'fDenyTSConnections = 0' ($ts.fDenyTSConnections -eq 0) $ts.fDenyTSConnections
Out-Check RDP 'NLA (UserAuthentication = 1)' ($rdp.UserAuthentication -eq 1) $rdp.UserAuthentication
Out-Check RDP 'PortNumber = 3389' ($rdp.PortNumber -eq 3389) $rdp.PortNumber
$listen = Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue | Where-Object LocalPort -in 22, 3389, $rdp.PortNumber |
    Select-Object -ExpandProperty LocalPort -Unique
Out-Check RDP 'listening ports (22, RDP)' (($listen -contains 22) -and ($listen -contains $rdp.PortNumber)) ($listen -join ', ')
$fwRdp = Get-NetFirewallRule -DisplayGroup 'Remote Desktop' -ErrorAction SilentlyContinue | Where-Object Enabled -eq 'True'
$fwPorts = ($fwRdp | Get-NetFirewallPortFilter).LocalPort | Select-Object -Unique
$fwScope = ($fwRdp | Get-NetFirewallAddressFilter).RemoteAddress | Select-Object -Unique
Out-Check RDP 'firewall group ports' ($fwPorts -contains [string]$rdp.PortNumber) ($fwPorts -join ', ')
Out-Check RDP 'firewall group scope' ($true) ($fwScope -join ', ')
Out-Check RDP 'Remote Desktop Users members' ($true) ((Get-LocalGroupMember 'Remote Desktop Users' -ErrorAction SilentlyContinue).Name -join ', ')

# --- Events ---
$sshEv = Get-WinEvent -LogName 'OpenSSH/Operational' -MaxEvents 5 -ErrorAction SilentlyContinue | ForEach-Object { "$($_.TimeCreated.ToString('s')) $($_.Id) $(($_.Message -split "`n")[0])" }
Out-Check Events 'OpenSSH/Operational (last 5)' ($true) $sshEv
$rcm = Get-WinEvent -LogName 'Microsoft-Windows-TerminalServices-RemoteConnectionManager/Operational' -MaxEvents 5 -ErrorAction SilentlyContinue |
    ForEach-Object { "$($_.TimeCreated.ToString('s')) $($_.Id)" }
Out-Check Events 'RemoteConnectionManager (last 5)' ($true) $rcm

# --- Arc ---
$agent = Join-Path $env:ProgramFiles 'AzureConnectedMachineAgent\azcmagent.exe'
if (Test-Path $agent) {
    $cfg = & $agent config list 2>&1 | Select-String -Pattern 'incomingconnections'
    Out-Check Arc 'incomingconnections settings' ($true) $cfg
}
