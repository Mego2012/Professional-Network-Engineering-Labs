#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Read-only health check of a Windows Update client that should report to WSUS.

.DESCRIPTION
    Checks, in order, and prints PASS/FAIL with evidence:
      1. Policy: WUServer/WUStatusServer/TargetGroup/UseWUServer in the policy registry
      2. Name resolution: DNS answer vs. effective answer (hosts file override detection)
      3. Connectivity: TCP to the WSUS port and HTTP GET of /ClientWebService/client.asmx
         (HTTP 200 expected; 503 = WsusPool stopped)
      4. Services: wuauserv and BITS start type and status
      5. Identity: SusClientId (compare across clients to detect clones)
      6. Event log: last Windows Update client errors (event 20, 25, 31) in the operational log
    Nothing is changed.

.PARAMETER Hours
    Event-log window. Default 24.

.EXAMPLE
    .\Test-LabWsusClientHealth.ps1

.NOTES
    Lab: win-lab-04-06-03-bmr-recovery-and-wsus-client-repair. Static review only - not executed.
#>
[CmdletBinding()]
param(
    [ValidateRange(1, 720)][int]$Hours = 24
)

$ErrorActionPreference = 'Continue'
function Write-Check([string]$Name, [bool]$Ok, [string]$Evidence) {
    '{0,-5} {1,-22} {2}' -f $(if ($Ok) { 'PASS' } else { 'FAIL' }), $Name, $Evidence
}

$pol = Get-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -ErrorAction SilentlyContinue
$au = Get-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU -ErrorAction SilentlyContinue
Write-Check 'Policy' ([bool]($pol.WUServer -and $au.UseWUServer -eq 1)) "WUServer=$($pol.WUServer) TargetGroup=$($pol.TargetGroup) UseWUServer=$($au.UseWUServer)"

if ($pol.WUServer) {
    $uri = [uri]$pol.WUServer
    $dns = (Resolve-DnsName -Name $uri.Host -Type A -DnsOnly -ErrorAction SilentlyContinue | Where-Object Type -eq 'A').IPAddress
    $eff = ([System.Net.Dns]::GetHostAddresses($uri.Host) | Where-Object AddressFamily -eq 'InterNetwork').IPAddressToString
    Write-Check 'Name resolution' ([bool]$dns -and (@($eff)[0] -in $dns)) "DNS=$($dns -join ',') effective=$($eff -join ',') (mismatch = hosts file/cache)"

    $tcp = Test-NetConnection -ComputerName $uri.Host -Port $uri.Port -InformationLevel Quiet -WarningAction SilentlyContinue
    Write-Check 'TCP' $tcp "$($uri.Host):$($uri.Port)"
    try {
        $r = Invoke-WebRequest -Uri ($pol.WUServer.TrimEnd('/') + '/ClientWebService/client.asmx') -UseBasicParsing -TimeoutSec 15
        Write-Check 'HTTP' ($r.StatusCode -eq 200) "client.asmx -> $($r.StatusCode)"
    }
    catch { Write-Check 'HTTP' $false "client.asmx -> $($_.Exception.Message)" }
}

foreach ($svc in 'wuauserv', 'BITS') {
    $s = Get-Service -Name $svc
    Write-Check "Service $svc" ($s.StartType -ne 'Disabled') "StartType=$($s.StartType) Status=$($s.Status)"
}

$id = (Get-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate -ErrorAction SilentlyContinue).SusClientId
Write-Check 'SusClientId' ([bool]$id) "$id (must be unique per computer)"

$errors = Get-WinEvent -FilterHashtable @{ LogName = 'Microsoft-Windows-WindowsUpdateClient/Operational'; Id = 20, 25, 31; StartTime = (Get-Date).AddHours(-$Hours) } -ErrorAction SilentlyContinue
Write-Check 'Update client errors' (-not $errors) "$(@($errors).Count) error event(s) in $Hours h"
$errors | Select-Object -First 5 TimeCreated, Id, Message | Format-Table -Wrap
