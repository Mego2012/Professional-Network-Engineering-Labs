<#
.SYNOPSIS
    Read-only verification of the lab server baseline.

.DESCRIPTION
    Implements the verification step of lab win-lab-01-01-server-core-deployment.
    Runs a set of checks against the local computer, or remotely through
    Invoke-Command, and returns one PSCustomObject per check with Pass/Fail.
    Nothing is changed, so the script needs no -WhatIf.

.PARAMETER ComputerName
    Server to test. Defaults to the local computer.

.PARAMETER Credential
    Optional credential for remote checks (workgroup lab).

.PARAMETER ExpectedIPAddress
    Address the server should have.

.PARAMETER ExpectedDnsServer
    DNS server the client should use first.

.EXAMPLE
    .\Test-ServerBaseline.ps1 -ComputerName SRV01 -Credential (Get-Credential SRV01\Administrator)

.NOTES
    Lab: win-lab-01-01-server-core-deployment. Validation status: static review.
#>
[CmdletBinding()]
param(
    [ValidateNotNullOrEmpty()]
    [string]$ComputerName = $env:COMPUTERNAME,

    [System.Management.Automation.PSCredential]
    [System.Management.Automation.Credential()]
    $Credential = [System.Management.Automation.PSCredential]::Empty,

    [ValidatePattern('^10\.0\.100\.\d{1,3}$')]
    [string]$ExpectedIPAddress = '10.0.100.20',

    [ValidateNotNullOrEmpty()]
    [string]$ExpectedDnsServer = '10.0.100.1'
)

$check = {
    param($ip, $dns)
    $cfg = Get-NetIPConfiguration | Where-Object { $_.IPv4Address.IPAddress -contains $ip }
    $netProfile = if ($cfg) { Get-NetConnectionProfile -InterfaceIndex $cfg.InterfaceIndex } else { $null }
    $lic = Get-CimInstance -ClassName SoftwareLicensingProduct -Filter "PartialProductKey IS NOT NULL AND Name LIKE 'Windows%'"
    $info = Get-ComputerInfo -Property CsName, WindowsInstallationType, OsName
    $winrm = Get-Service -Name WinRM

    [pscustomobject]@{ Check = 'Installation type'; Value = $info.WindowsInstallationType; Pass = $true }
    [pscustomobject]@{ Check = 'Static IPv4'; Value = $ip; Pass = [bool]$cfg -and ($cfg.NetIPv4Interface.Dhcp -eq 'Disabled') }
    [pscustomobject]@{ Check = 'DNS client'; Value = ($cfg.DNSServer.ServerAddresses -join ','); Pass = $cfg.DNSServer.ServerAddresses -contains $dns }
    [pscustomobject]@{ Check = 'Network profile'; Value = $netProfile.NetworkCategory; Pass = $netProfile.NetworkCategory -ne 'Public' }
    [pscustomobject]@{ Check = 'WinRM service'; Value = "$($winrm.Status)/$($winrm.StartType)"; Pass = $winrm.Status -eq 'Running' }
    [pscustomobject]@{ Check = 'License status'; Value = ($lic.LicenseStatus -join ','); Pass = $lic.LicenseStatus -contains 1 }
    [pscustomobject]@{ Check = 'Time zone'; Value = (Get-TimeZone).Id; Pass = $true }
}

if ($ComputerName -eq $env:COMPUTERNAME) {
    $results = & $check $ExpectedIPAddress $ExpectedDnsServer
}
else {
    $icm = @{ ComputerName = $ComputerName; ScriptBlock = $check; ArgumentList = $ExpectedIPAddress, $ExpectedDnsServer }
    if ($Credential -ne [System.Management.Automation.PSCredential]::Empty) { $icm.Credential = $Credential }
    $results = Invoke-Command @icm | Select-Object Check, Value, Pass
}

$results | Format-Table -AutoSize | Out-String | Write-Output
$failed = @($results | Where-Object { -not $_.Pass })
Write-Output ("{0} checks, {1} failed" -f @($results).Count, $failed.Count)
