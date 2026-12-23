<#
.SYNOPSIS
    Read-only acceptance test for a Veeam Software Appliance deployment (lab 01-02).

.DESCRIPTION
    Runs on the admin workstation ADM01. Checks forward and reverse DNS of the appliance, that the
    Host Management web UI (TCP 10443) and the backup server web UI (TCP 443) answer, that SSH (TCP 22)
    is NOT reachable, and - if the Veeam PowerShell module can connect to the appliance - lists the
    managed Hyper-V host, the repositories and the licence. Nothing is changed.

.PARAMETER Appliance
    FQDN of the appliance (default vsa01.corp.example.com).

.PARAMETER HyperVHost
    FQDN of the Hyper-V host that must be registered (default hv01.corp.example.com).

.EXAMPLE
    .\Test-VsaDeployment.ps1 | Format-Table -AutoSize

.NOTES
    Lab: vbr-lab-01-02-software-appliance-deployment. Validation status: static review (not executed).
    Ports per the Veeam v13 Help Center (Used Ports, Host Management): 10443 Host Management web UI,
    443 backup server web UI. Confirm for your build.
    Cmdlets: Resolve-DnsName, Test-NetConnection, Connect-VBRServer, Get-VBRServer,
    Get-VBRBackupRepository, Get-VBRInstalledLicense, Disconnect-VBRServer.
#>
[CmdletBinding()]
param(
    [string]$Appliance = 'vsa01.corp.example.com',
    [string]$HyperVHost = 'hv01.corp.example.com'
)

$ErrorActionPreference = 'Stop'

function New-Result {
    param([string]$Check, [string]$Target, [bool]$Passed, [string]$Detail)
    [pscustomobject]@{ Check = $Check; Target = $Target; Passed = $Passed; Detail = $Detail }
}

# DNS forward and reverse
$ip = $null
try {
    $ip = (Resolve-DnsName -Name $Appliance -Type A -ErrorAction Stop | Select-Object -First 1).IPAddress
    New-Result 'DNS forward' $Appliance $true $ip
}
catch {
    New-Result 'DNS forward' $Appliance $false $_.Exception.Message
}
if ($ip) {
    try {
        $ptr = (Resolve-DnsName -Name $ip -Type PTR -ErrorAction Stop | Select-Object -First 1).NameHost
        New-Result 'DNS reverse' $ip ($ptr -eq $Appliance) $ptr
    }
    catch {
        New-Result 'DNS reverse' $ip $false 'No PTR record'
    }
}

# Ports that must be open, and SSH that must be closed
$open = @{ 10443 = 'Host Management web UI'; 443 = 'Backup server web UI / console' }
foreach ($port in $open.Keys) {
    $ok = Test-NetConnection -ComputerName $Appliance -Port $port -InformationLevel Quiet -WarningAction SilentlyContinue
    New-Result "TCP $port" $Appliance ([bool]$ok) $open[$port]
}
$ssh = Test-NetConnection -ComputerName $Appliance -Port 22 -InformationLevel Quiet -WarningAction SilentlyContinue
New-Result 'TCP 22 closed' $Appliance (-not $ssh) $(if ($ssh) { 'SSH reachable - check Host Management remote access' } else { 'SSH not reachable (expected)' })

# Backup server inventory (optional: depends on remote PowerShell support for the appliance in your build)
if (-not (Get-Module -ListAvailable -Name Veeam.Backup.PowerShell)) {
    Write-Warning 'Veeam.Backup.PowerShell not installed on this machine - install the VBR console. Inventory checks skipped.'
    return
}
Import-Module Veeam.Backup.PowerShell
try {
    Connect-VBRServer -Server $Appliance -Credential (Get-Credential -Message "Backup server account on $Appliance")
}
catch {
    Write-Warning "Could not connect to $Appliance with PowerShell: $($_.Exception.Message). Use the console for criteria 6 and 7."
    return
}
try {
    $hv = Get-VBRServer -Name $HyperVHost -ErrorAction SilentlyContinue
    New-Result 'Managed server' $HyperVHost ([bool]$hv) $(if ($hv) { [string]$hv.Type } else { 'not registered' })
    foreach ($repo in Get-VBRBackupRepository) {
        New-Result 'Repository' $repo.Name $true ([string]$repo.Path)
    }
    $lic = Get-VBRInstalledLicense
    New-Result 'Licence' ([string]$lic.Edition) ([string]$lic.Status -eq 'Valid') ("Status {0}" -f $lic.Status)
}
finally {
    Disconnect-VBRServer
}
