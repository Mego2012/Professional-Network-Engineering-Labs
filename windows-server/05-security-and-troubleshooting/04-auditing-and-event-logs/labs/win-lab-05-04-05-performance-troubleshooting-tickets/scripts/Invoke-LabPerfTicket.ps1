#Requires -RunAsAdministrator
<#
.SYNOPSIS
    ANSWER KEY - injects the four tickets of win-lab-05-04-05 on SRV01 (T1, T2) and prints the host steps (T3, T4).
.DESCRIPTION
    T1 Scheduled task 'InventoryScan' (SYSTEM) starts every 10 minutes and spins one PowerShell loop per core for 8 min
    T2 Scheduled task 'ReportAgent' starts a PowerShell process that adds 50 MB of private memory every 20 s (cap 2.5 GB)
    T3 Host: SRV01 data disk limited to 50 IOPS with Set-VMHardDiskDrive -MaximumIOPS
    T4 Host: SRV01 network adapter capped at 10 Mbit/s with Set-VMNetworkAdapter -MaximumBandwidth
    -Remove undoes T1/T2. Supports -WhatIf. Lab VMs only.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateSet('T1', 'T2', 'T3', 'T4')] [string[]] $Ticket,
    [switch] $Remove
)
$ErrorActionPreference = 'Stop'

if ($Remove) {
    if ($PSCmdlet.ShouldProcess('InventoryScan, ReportAgent', 'Remove tasks and stop processes')) {
        'InventoryScan', 'ReportAgent' | ForEach-Object { Unregister-ScheduledTask -TaskName $_ -Confirm:$false -ErrorAction SilentlyContinue }
        Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object CommandLine -match 'LabTicket' |
            ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
        Get-Job -ErrorAction SilentlyContinue | Remove-Job -Force
        Remove-Item C:\ProgramData\LabTicket -Recurse -Force -ErrorAction SilentlyContinue
    }
    return
}

$dir = 'C:\ProgramData\LabTicket'
function Register-LabTask([string] $Name, [string] $Body, $Trigger, [string] $Description) {
    New-Item $dir -ItemType Directory -Force | Out-Null
    $file = Join-Path $dir "$Name.ps1"
    Set-Content -Path $file -Value $Body
    $act = New-ScheduledTaskAction -Execute powershell.exe -Argument "-NoProfile -ExecutionPolicy Bypass -File $file"
    Register-ScheduledTask -TaskName $Name -Action $act -Trigger $Trigger -User SYSTEM -Description $Description -Force | Out-Null
}

foreach ($t in $Ticket) {
    switch ($t) {
        'T1' {
            $body = '$e = (Get-Date).AddMinutes(8)' + "`n" + '1..[Environment]::ProcessorCount | ForEach-Object { Start-Job { param($x) while ((Get-Date) -lt $x) { } } -ArgumentList $e } | Wait-Job | Remove-Job'
            if ($PSCmdlet.ShouldProcess('InventoryScan', 'Register CPU task')) {
                Register-LabTask InventoryScan $body (New-ScheduledTaskTrigger -Once -At (Get-Date) -RepetitionInterval (New-TimeSpan -Minutes 10)) 'Software inventory'
            }
        }
        'T2' {
            $body = '$l = [Collections.Generic.List[byte[]]]::new(); $r = [Security.Cryptography.RandomNumberGenerator]::Create()' + "`n" +
                'while ($l.Count -lt 50) { $b = New-Object byte[] 50MB; $r.GetBytes($b); $l.Add($b); Start-Sleep 20 }' + "`n" + 'Start-Sleep 86400'
            if ($PSCmdlet.ShouldProcess('ReportAgent', 'Register leaking task')) {
                Register-LabTask ReportAgent $body (New-ScheduledTaskTrigger -AtStartup) 'Reporting agent'
                Start-ScheduledTask ReportAgent
            }
        }
        'T3' { Write-Output 'T3 (host): Get-VMHardDiskDrive SRV01 | Where-Object ControllerLocation -eq 1 | Set-VMHardDiskDrive -MaximumIOPS 50' }
        'T4' { Write-Output 'T4 (host): Get-VMNetworkAdapter SRV01 | Set-VMNetworkAdapter -MaximumBandwidth 10000000' }
    }
    Write-Output "Injected $t"
}
