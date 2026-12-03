<#
.SYNOPSIS
    Read-only health check of the lab Veeam deployment (services, ports, inventory, licence).

.DESCRIPTION
    Implements Task 5 (Verification) of lab vbr-lab-01-01-deploy-backup-server. Run on VBR01.
    Checks:
      - Veeam and PostgreSQL services on the backup server are running.
      - TCP reachability from VBR01 to each managed host on the core Veeam ports
        (445, 135, 6160, 6162, 6163). The 2500-3300 data mover range is NOT tested: those ports
        only listen while a transfer is running, so a negative result would be meaningless.
      - Inventory returned by Get-VBRServer and Get-VBRBackupRepository.
      - Installed licence edition and expiry.
    The script changes nothing; it supports -WhatIf only for consistency with the lab toolset.

.PARAMETER ManagedHost
    Hosts to test (default hv01.corp.example.com).

.PARAMETER Port
    TCP ports to test on each managed host.

.EXAMPLE
    .\Test-VbrDeployment.ps1 | Format-Table -AutoSize

.NOTES
    Lab: vbr-lab-01-01-deploy-backup-server. Validation status: static review.
    Veeam PowerShell reference: https://helpcenter.veeam.com/docs/vbr/powershell/
    Port list: "Used Ports" in the VBR User Guide for your version.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string[]]$ManagedHost = @('hv01.corp.example.com'),

    [int[]]$Port = @(445, 135, 6160, 6162, 6163)
)

$ErrorActionPreference = 'Stop'
$results = [System.Collections.Generic.List[object]]::new()

function Add-Result {
    param([string]$Check, [string]$Target, [bool]$Passed, [string]$Detail)
    $results.Add([pscustomobject]@{ Check = $Check; Target = $Target; Passed = $Passed; Detail = $Detail })
}

# Services on the backup server
foreach ($svc in Get-Service -Name 'Veeam*', 'postgresql*' -ErrorAction SilentlyContinue) {
    Add-Result -Check 'Service' -Target $svc.Name -Passed ($svc.Status -eq 'Running') -Detail $svc.Status
}

# Ports to managed hosts
foreach ($h in $ManagedHost) {
    foreach ($p in $Port) {
        $t = Test-NetConnection -ComputerName $h -Port $p -WarningAction SilentlyContinue
        Add-Result -Check "TCP $p" -Target $h -Passed $t.TcpTestSucceeded -Detail $t.RemoteAddress
    }
}

# Veeam inventory (console credentials prompted)
Import-Module Veeam.Backup.PowerShell
Connect-VBRServer -Server localhost -Credential (Get-Credential -Message 'Veeam console account')
try {
    foreach ($srv in Get-VBRServer) {
        Add-Result -Check 'Managed server' -Target $srv.Name -Passed $true -Detail $srv.Type
    }
    foreach ($repo in Get-VBRBackupRepository) {
        Add-Result -Check 'Repository' -Target $repo.Name -Passed $true -Detail $repo.Path
    }
    $lic = Get-VBRInstalledLicense
    Add-Result -Check 'Licence' -Target $lic.Edition -Passed ($lic.Status -eq 'Valid') -Detail "$($lic.Type) expires $($lic.ExpirationDate)"
}
finally {
    Disconnect-VBRServer
}

$results
if ($results.Passed -contains $false) {
    Write-Warning "$(@($results | Where-Object { -not $_.Passed }).Count) check(s) failed."
}
