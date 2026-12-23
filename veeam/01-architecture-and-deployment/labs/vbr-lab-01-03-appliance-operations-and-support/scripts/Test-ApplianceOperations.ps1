<#
.SYNOPSIS
    Read-only checks for lab 01-03: infrastructure appliance exposure, repository, last job result, support files.

.DESCRIPTION
    Runs on ADM01. Confirms that the Veeam Infrastructure Appliance does not expose its Host Management web UI
    (TCP 10443) or SSH (TCP 22) while the Veeam Data Mover port (TCP 6162) answers, that the appliance is a managed
    server with repository VIA-HR-01, that the last session of the lab job succeeded, and that the support files
    were collected. Nothing is changed.

.PARAMETER BackupServer
    Backup server to connect to (default vsa01.corp.example.com).

.PARAMETER Repository
    Name of the hardened repository (default VIA-HR-01).

.PARAMETER JobName
    Backup job to check (default BJ-VSA-APP01).

.PARAMETER SupportFolder
    Folder with the support bundle and exported logs (default C:\Support).

.EXAMPLE
    .\Test-ApplianceOperations.ps1 | Format-Table -AutoSize

.NOTES
    Lab: vbr-lab-01-03-appliance-operations-and-support. Validation status: static review (not executed).
    Cmdlets: Test-NetConnection, Connect-VBRServer, Get-VBRServer, Get-VBRBackupRepository,
    Get-VBRBackupSession, Disconnect-VBRServer.
#>
[CmdletBinding()]
param(
    [string]$BackupServer = 'vsa01.corp.example.com',
    [string]$Appliance = 'via01.corp.example.com',
    [string]$Repository = 'VIA-HR-01',
    [string]$JobName = 'BJ-VSA-APP01',
    [string]$SupportFolder = 'C:\Support'
)

$ErrorActionPreference = 'Stop'

function New-Result {
    param([string]$Check, [string]$Target, [bool]$Passed, [string]$Detail)
    [pscustomobject]@{ Check = $Check; Target = $Target; Passed = $Passed; Detail = $Detail }
}

function Test-Port {
    param([string]$ComputerName, [int]$Port)
    [bool](Test-NetConnection -ComputerName $ComputerName -Port $Port -InformationLevel Quiet -WarningAction SilentlyContinue)
}

$web = Test-Port -ComputerName $Appliance -Port 10443
New-Result 'TCP 10443 closed' $Appliance (-not $web) $(if ($web) { 'Host Management web UI still enabled' } else { 'Host Management web UI disabled' })
$ssh = Test-Port -ComputerName $Appliance -Port 22
New-Result 'TCP 22 closed' $Appliance (-not $ssh) $(if ($ssh) { 'SSH reachable' } else { 'SSH not reachable' })
$dm = Test-Port -ComputerName $Appliance -Port 6162
New-Result 'TCP 6162' $Appliance $dm 'Veeam Data Mover reachable'

Import-Module Veeam.Backup.PowerShell
Connect-VBRServer -Server $BackupServer -Credential (Get-Credential -Message "Backup server account on $BackupServer")
try {
    $srv = Get-VBRServer -Name $Appliance -ErrorAction SilentlyContinue
    New-Result 'Managed server' $Appliance ([bool]$srv) $(if ($srv) { [string]$srv.Type } else { 'not registered' })

    $repo = Get-VBRBackupRepository -Name $Repository -ErrorAction SilentlyContinue
    New-Result 'Repository' $Repository ([bool]$repo) $(if ($repo) { [string]$repo.Path } else { 'not found' })

    $last = Get-VBRBackupSession | Where-Object { $_.JobName -eq $JobName } |
        Sort-Object CreationTime -Descending | Select-Object -First 1
    if ($last) {
        New-Result 'Last session' $JobName ([string]$last.Result -eq 'Success') ("{0} {1:yyyy-MM-dd HH:mm}" -f $last.Result, $last.CreationTime)
    }
    else {
        New-Result 'Last session' $JobName $false 'no session found'
    }
}
finally {
    Disconnect-VBRServer
}

$files = @(Get-ChildItem -Path $SupportFolder -File -Recurse -ErrorAction SilentlyContinue)
$sizeMb = [math]::Round((($files | Measure-Object -Property Length -Sum).Sum) / 1MB, 1)
New-Result 'Support files' $SupportFolder ($files.Count -ge 2) ("{0} file(s), {1} MB" -f $files.Count, $sizeMb)
