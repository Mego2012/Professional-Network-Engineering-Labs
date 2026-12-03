<#
.SYNOPSIS
    Read-only summary of the protection state of a Windows client running KES for Windows.

.DESCRIPTION
    Collects, without changing anything:
      * KES (avp) and Network Agent (klnagent) service state
      * Antivirus and firewall products registered in Windows Security Center, with the
        productState decoded into Enabled / UpToDate
      * Microsoft Defender Antivirus running mode (should be Passive or not running when a
        third-party product is the primary antivirus)
      * Windows Defender Firewall profile state (KES Firewall normally takes over and Security
        Center shows the Kaspersky firewall product)
      * TCP reachability of the Administration Server agent port (default 13000), to detect a
        KES Firewall rule that blocks management traffic
      * Removable disks currently attached (for Device Control tests)
    Component-level status (which KES components are running) is authoritative in KSC:
    device properties > Applications > KES > Components.

.PARAMETER AdministrationServer
    Administration Server FQDN.

.PARAMETER AgentPort
    Administration Server port used by Network Agent (TLS).

.EXAMPLE
    .\Get-KesProtectionStatus.ps1

.NOTES
    Lab: ksc-lab-04-01-kes-protection-components. Validation status: static review.
#>
[CmdletBinding()]
param(
    [string]$AdministrationServer = 'KSC01.corp.example.com',
    [ValidateRange(1, 65535)]
    [int]$AgentPort = 13000
)

$ErrorActionPreference = 'Stop'

function ConvertFrom-ProductState {
    param([int]$State)
    $hex = '{0:x6}' -f $State
    [pscustomobject]@{
        Enabled  = $hex.Substring(2, 2) -in @('10', '11')
        UpToDate = $hex.Substring(4, 2) -eq '00'
    }
}

Write-Output '=== Services ==='
foreach ($n in 'avp', 'klnagent') {
    $s = Get-Service -Name $n -ErrorAction SilentlyContinue
    '{0,-10} {1}' -f $n, $(if ($s) { $s.Status } else { 'NotInstalled' }) | Write-Output
}

Write-Output "`n=== Windows Security Center ==="
foreach ($class in 'AntiVirusProduct', 'FirewallProduct') {
    $items = Get-CimInstance -Namespace root/SecurityCenter2 -ClassName $class -ErrorAction SilentlyContinue
    foreach ($i in $items) {
        $st = ConvertFrom-ProductState -State $i.productState
        '{0,-17} {1} (enabled={2}, upToDate={3})' -f $class, $i.displayName, $st.Enabled, $st.UpToDate | Write-Output
    }
    if (-not $items) { "$class : none registered" | Write-Output }
}

Write-Output "`n=== Microsoft Defender ==="
$mp = Get-MpComputerStatus -ErrorAction SilentlyContinue
if ($mp) {
    "AMRunningMode: $($mp.AMRunningMode)  RealTimeProtectionEnabled: $($mp.RealTimeProtectionEnabled)" | Write-Output
}
else { 'Defender status not available (service disabled or removed).' | Write-Output }

Write-Output "`n=== Windows Defender Firewall profiles ==="
Get-NetFirewallProfile | Select-Object Name, Enabled | Format-Table -AutoSize | Out-String | Write-Output

Write-Output '=== Administration Server reachability ==='
$client = [System.Net.Sockets.TcpClient]::new()
try {
    $ok = $client.ConnectAsync($AdministrationServer, $AgentPort).Wait(2000) -and $client.Connected
}
catch { $ok = $false }
finally { $client.Dispose() }
"TCP $AdministrationServer`:$AgentPort reachable: $ok" | Write-Output
if (-not $ok) {
    Write-Warning 'Agent port unreachable. If this started after a KES policy change, check KES Firewall packet rules for Network Agent traffic.'
}

Write-Output "`n=== Removable disks ==="
$usb = Get-Disk -ErrorAction SilentlyContinue | Where-Object BusType -EQ 'USB'
if ($usb) {
    $usb | Select-Object Number, FriendlyName, Size, OperationalStatus | Format-Table -AutoSize | Out-String | Write-Output
}
else { 'No USB disks attached.' | Write-Output }
