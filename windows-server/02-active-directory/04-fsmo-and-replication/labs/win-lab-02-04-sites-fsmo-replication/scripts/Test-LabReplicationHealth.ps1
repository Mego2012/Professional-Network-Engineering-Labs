<#
.SYNOPSIS
    Read-only replication, site and SYSVOL (DFSR) health report.

.DESCRIPTION
    Verification script for lab win-lab-02-04-sites-fsmo-replication. Reports:
      * FSMO holders (netdom-equivalent via the AD module)
      * Each DC's site and whether its IP falls into a subnet of that site
      * Inbound replication partner metadata (last success, last result, failures)
      * repadmin /replsummary
      * SYSVOL DFSR replicated-folder state per DC (root\MicrosoftDFS,
        DfsrReplicatedFolderInfo, State 4 = Normal)
      * Time offset of each DC relative to the PDC emulator (w32tm /monitor)

.PARAMETER DomainName
    Domain to check.

.EXAMPLE
    .\Test-LabReplicationHealth.ps1

.NOTES
    Lab: win-lab-02-04-sites-fsmo-replication. Validation status: static review.
#>
[CmdletBinding()]
param(
    [ValidatePattern('^([a-z0-9-]+\.)+[a-z]{2,}$')]
    [string]$DomainName = 'corp.example.com'
)

#Requires -Modules ActiveDirectory
$ErrorActionPreference = 'Stop'

function Test-LabIPInSubnet {
    param([string]$IPAddress, [string]$Cidr)
    $net, $bits = $Cidr -split '/'
    $mask = [uint32]([math]::Pow(2, 32) - [math]::Pow(2, 32 - [int]$bits))
    $toInt = { param($a) $b = ([System.Net.IPAddress]::Parse($a)).GetAddressBytes(); [array]::Reverse($b); [BitConverter]::ToUInt32($b, 0) }
    ((& $toInt $IPAddress) -band $mask) -eq ((& $toInt $net) -band $mask)
}

Write-Output '=== FSMO ==='
$d = Get-ADDomain -Identity $DomainName
$f = Get-ADForest -Identity $DomainName
[pscustomobject]@{
    PDC = $d.PDCEmulator; RID = $d.RIDMaster; Infra = $d.InfrastructureMaster
    Schema = $f.SchemaMaster; Naming = $f.DomainNamingMaster
} | Format-List | Out-String | Write-Output

Write-Output '=== DC site placement ==='
$subnets = Get-ADReplicationSubnet -Filter *
$dcs = Get-ADDomainController -Filter * -Server $DomainName
$dcs | ForEach-Object {
    $dc = $_
    $match = $subnets | Where-Object { Test-LabIPInSubnet -IPAddress $dc.IPv4Address -Cidr $_.Name } | Select-Object -First 1
    $subnetSite = if ($match) { ($match.Site -split ',')[0] -replace '^CN=' } else { '<no subnet>' }
    [pscustomobject]@{ DC = $dc.Name; IPv4 = $dc.IPv4Address; Site = $dc.Site; SubnetSite = $subnetSite; Consistent = ($subnetSite -eq $dc.Site) }
} | Format-Table -AutoSize | Out-String | Write-Output

Write-Output '=== Inbound replication partners ==='
$meta = foreach ($dc in $dcs) {
    Get-ADReplicationPartnerMetadata -Target $dc.HostName -Partition * -ErrorAction SilentlyContinue |
        Select-Object @{ Name = 'Server'; Expression = { $dc.Name } },
            @{ Name = 'Partner'; Expression = { ($_.Partner -split ',')[1] -replace '^CN=' } },
            @{ Name = 'Partition'; Expression = { ($_.Partition -split ',')[0] } },
            LastReplicationSuccess, LastReplicationResult, ConsecutiveReplicationFailures
}
$meta | Format-Table -AutoSize | Out-String -Width 200 | Write-Output

& repadmin.exe /replsummary | Write-Output

Write-Output '=== SYSVOL (DFSR) ==='
$stateText = @{ 0 = 'Uninitialized'; 1 = 'Initialized'; 2 = 'Initial Sync'; 3 = 'Auto Recovery'; 4 = 'Normal'; 5 = 'In Error' }
foreach ($dc in $dcs) {
    try {
        $rf = Get-CimInstance -ComputerName $dc.HostName -Namespace root\MicrosoftDFS -ClassName DfsrReplicatedFolderInfo `
            -Filter "ReplicatedFolderName='SYSVOL Share'" -ErrorAction Stop
        [pscustomobject]@{ DC = $dc.Name; State = $stateText[[int]$rf.State]; Healthy = ($rf.State -eq 4) }
    }
    catch {
        [pscustomobject]@{ DC = $dc.Name; State = "Query failed: $($_.Exception.Message)"; Healthy = $false }
    }
}

Write-Output '=== Time (w32tm /monitor) ==='
& w32tm.exe /monitor /domain:$DomainName /nowarn | Select-String -Pattern 'NTP:|\*\*\*' | ForEach-Object { $_.Line.Trim() }
