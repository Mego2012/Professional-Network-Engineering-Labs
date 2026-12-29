<#
.SYNOPSIS
    Shows the security settings a Windows Wi-Fi client negotiated (SSID, authentication, cipher, band, signal)
    and lists nearby networks with their authentication type. Read-only.
.EXAMPLE
    .\Get-LabWifiStatus.ps1
#>
[CmdletBinding()]
param()

Write-Output '== Current connection (netsh wlan show interfaces)'
$iface = netsh wlan show interfaces
$iface | Select-String -Pattern '^\s*(Name|State|SSID|Authentication|Cipher|Radio type|Band|Channel|Signal)\s*:' |
    ForEach-Object { $_.Line.Trim() }

Write-Output ''
Write-Output '== Networks in range (netsh wlan show networks)'
$current = $null
foreach ($line in (netsh wlan show networks mode=bssid)) {
    if ($line -match '^SSID \d+ : (.*)$') {
        $current = if ($Matches[1]) { $Matches[1] } else { '<hidden>' }
    }
    elseif ($line -match '^\s+Authentication\s+:\s+(.*)$') {
        [pscustomobject]@{ SSID = $current; Authentication = $Matches[1].Trim() }
    }
}

Write-Output ''
Write-Output '== Saved profiles that connect even when the SSID is hidden (they probe for it everywhere)'
foreach ($p in (netsh wlan show profiles | Select-String 'All User Profile\s+:\s+(.*)$')) {
    $name = $p.Matches[0].Groups[1].Value.Trim()
    $detail = netsh wlan show profile name="$name"
    if ($detail -match 'Connect even if this network is not broadcasting') {
        Write-Output "  $name"
    }
}
