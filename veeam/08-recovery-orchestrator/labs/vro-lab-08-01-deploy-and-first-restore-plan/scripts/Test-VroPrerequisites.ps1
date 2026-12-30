<#
.SYNOPSIS
    Read-only pre-installation checks for a lab Veeam Recovery Orchestrator 13 server (VRO01).

.DESCRIPTION
    Checks the documented deployment limits and the network paths Orchestrator needs, without changing anything:
      - OS is 64-bit Windows Server 2016-2025, not Server Core, not a domain controller
      - Veeam ONE and Veeam Backup Enterprise Manager are NOT installed on this machine (both unsupported here)
      - TCP reachability: VBR servers (445 and 135 for agent deployment; 8888 once the agent is installed),
        vCenter / Hyper-V hosts (443 / 135), SQL Server (1433) if remote
      - DNS forward lookup of every target (use DNS names, not IP addresses, when you add VBR servers)
    Values come from the Veeam Recovery Orchestrator 13 User Guide (system requirements, ports, permissions).

.PARAMETER VbrServer
    DNS names of the VBR servers that will receive an Orchestrator agent.

.PARAMETER Target
    Extra name -> ports pairs to test (vCenter, Hyper-V hosts, remote SQL Server).

.PARAMETER AgentInstalled
    Also test TCP 8888 on the VBR servers (after the agents are deployed).

.EXAMPLE
    .\Test-VroPrerequisites.ps1 -VbrServer vbr01.corp.example.com, vbrdr01.corp.example.com | Format-Table -AutoSize

.NOTES
    Static review only: parsed by reading, not executed in this repository's CI environment.
#>
[CmdletBinding()]
param(
    [string[]]$VbrServer = @('vbr01.corp.example.com'),
    [hashtable]$Target = @{ 'hv01.corp.example.com' = @(135, 445) },
    [switch]$AgentInstalled
)

$ErrorActionPreference = 'Stop'
$out = [System.Collections.Generic.List[object]]::new()
function Add-Check([string]$Area, [string]$Item, [bool]$Pass, [string]$Detail) {
    $out.Add([pscustomobject]@{ Area = $Area; Item = $Item; Result = $(if ($Pass) { 'PASS' } else { 'FAIL' }); Detail = $Detail })
}

$os = Get-CimInstance Win32_OperatingSystem
$cs = Get-CimInstance Win32_ComputerSystem
Add-Check 'OS' 'Windows Server 2016-2025' ($os.Caption -match 'Windows Server 20(16|19|22|25)') $os.Caption
Add-Check 'OS' '64-bit' ($os.OSArchitecture -match '64') $os.OSArchitecture
$core = -not (Test-Path "$env:windir\explorer.exe")
Add-Check 'OS' 'Not Server Core' (-not $core) $(if ($core) { 'Server Core detected' } else { 'Desktop Experience' })
# DomainRole 4 = backup DC, 5 = primary DC
Add-Check 'OS' 'Not a domain controller' ($cs.DomainRole -lt 4) "DomainRole=$($cs.DomainRole)"

$conflicts = Get-Service -ErrorAction SilentlyContinue |
    Where-Object { $_.DisplayName -match '^Veeam ONE|Veeam Backup Enterprise Manager' }
Add-Check 'Software' 'No Veeam ONE / Enterprise Manager here' (-not $conflicts) $(
    if ($conflicts) { ($conflicts.DisplayName -join ', ') } else { 'none found' })

$ports = @{}
foreach ($v in $VbrServer) { $ports[$v] = @(135, 445) + $(if ($AgentInstalled) { 8888 } else { @() }) }
foreach ($k in $Target.Keys) { $ports[$k] = $Target[$k] }

foreach ($name in $ports.Keys) {
    try {
        $ip = (Resolve-DnsName -Name $name -Type A -ErrorAction Stop | Where-Object Type -EQ 'A' | Select-Object -First 1).IPAddress
        Add-Check 'DNS' $name $true $ip
    }
    catch {
        Add-Check 'DNS' $name $false 'no A record'
        continue
    }
    foreach ($p in $ports[$name]) {
        $ok = (Test-NetConnection -ComputerName $name -Port $p -WarningAction SilentlyContinue).TcpTestSucceeded
        Add-Check 'TCP' "${name}:$p" $ok $(if ($ok) { 'open' } else { 'blocked or closed' })
    }
}

$out
Write-Host ("{0} checks, {1} failed" -f $out.Count, @($out | Where-Object Result -EQ 'FAIL').Count)
