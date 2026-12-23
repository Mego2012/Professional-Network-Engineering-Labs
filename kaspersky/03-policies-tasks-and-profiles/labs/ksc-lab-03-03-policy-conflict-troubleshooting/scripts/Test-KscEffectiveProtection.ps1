<#
.SYNOPSIS
    Measures the observable effect of the KES policy and profiles on a client, so that the
    effective policy can be proved from the device side during the policy-conflict drill.

.DESCRIPTION
    Probes (each can be skipped):
      * Exclusion - writes the harmless EICAR test string into a normal folder and into the
                    profile's excluded folder (default C:\Build). Expected with the Developers
                    profile active: detected in the normal folder, NOT detected in C:\Build.
      * Removable - lists removable volumes and tries to create and delete a small file on each.
                    Expected with the Kiosk profile active: write blocked.
      * Location  - prints the facts that Network Agent connection-profile switching rules
                    usually evaluate (DNS suffix, default gateway, DHCP server, reachability of
                    the Administration Server), to explain out-of-office policy activation.
      * Owner     - logged-on user and membership in the profile AD groups (token-based).
    The EICAR string is assembled at run time so this file is not itself detected. Use only on
    lab devices; detections create events in KSC. Supports -WhatIf.

.EXAMPLE
    .\Test-KscEffectiveProtection.ps1 | Format-List

.EXAMPLE
    .\Test-KscEffectiveProtection.ps1 -Probe Location, Owner

.NOTES
    Lab: ksc-lab-03-03-policy-conflict-troubleshooting. Validation status: static review.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateSet('Exclusion', 'Removable', 'Location', 'Owner')]
    [string[]]$Probe = @('Exclusion', 'Removable', 'Location', 'Owner'),
    [string]$NormalFolder = (Join-Path -Path $env:PUBLIC -ChildPath 'KesLabTest'),
    [string]$ExcludedFolder = 'C:\Build',
    [string]$ServerAddress = 'KSC01.corp.example.com',
    [string[]]$ProfileGroup = @('GG-Developers', 'GG-Kiosk-Devices'),
    [ValidateRange(1, 60)]
    [int]$WaitSeconds = 5
)

$ErrorActionPreference = 'Stop'
$result = [ordered]@{ ComputerName = $env:COMPUTERNAME }

function Test-EicarIn {
    param([string]$Folder)
    $eicar = 'X5O!P%@AP[4\PZX54(P^)7CC)7}$EICAR-' + 'STANDARD-ANTIVIRUS-TEST-FILE!$H+H*'
    if (-not (Test-Path -LiteralPath $Folder)) { New-Item -Path $Folder -ItemType Directory | Out-Null }
    $file = Join-Path -Path $Folder -ChildPath ('eicar-{0:HHmmss}.com' -f (Get-Date))
    try {
        [System.IO.File]::WriteAllText($file, $eicar, [System.Text.Encoding]::ASCII)
        Start-Sleep -Seconds $WaitSeconds
        if (-not (Test-Path -LiteralPath $file)) { return 'Detected (removed)' }
        try { $null = [System.IO.File]::ReadAllBytes($file) } catch { return 'Detected (read blocked)' }
        Remove-Item -LiteralPath $file -Force
        return 'NOT detected'
    }
    catch { return 'Detected (write blocked)' }
}

if ('Exclusion' -in $Probe -and $PSCmdlet.ShouldProcess("$NormalFolder and $ExcludedFolder", 'Write EICAR test files')) {
    $result.EicarNormalFolder = Test-EicarIn -Folder $NormalFolder
    $result.EicarExcludedFolder = Test-EicarIn -Folder $ExcludedFolder
}

if ('Removable' -in $Probe) {
    $vols = Get-Volume | Where-Object { $_.DriveType -eq 'Removable' -and $_.DriveLetter }
    if (-not $vols) {
        $result.RemovableWrite = 'no removable volume attached'
    }
    else {
        $out = foreach ($v in $vols) {
            $path = '{0}:\kes-lab-write-test.txt' -f $v.DriveLetter
            if ($PSCmdlet.ShouldProcess($path, 'Create and delete test file')) {
                try {
                    Set-Content -LiteralPath $path -Value 'test' -ErrorAction Stop
                    Remove-Item -LiteralPath $path -Force
                    "$($v.DriveLetter): write ALLOWED"
                }
                catch { "$($v.DriveLetter): write blocked" }
            }
        }
        $result.RemovableWrite = $out -join '; '
    }
}

if ('Location' -in $Probe) {
    $cfg = Get-NetIPConfiguration | Where-Object { $_.IPv4DefaultGateway } | Select-Object -First 1
    $adapter = Get-CimInstance -ClassName Win32_NetworkAdapterConfiguration -Filter 'IPEnabled = True' |
        Where-Object { $_.DefaultIPGateway } | Select-Object -First 1
    $result.DnsSuffix = (Get-DnsClient -InterfaceIndex $cfg.InterfaceIndex).ConnectionSpecificSuffix
    $result.PrimaryDnsSuffix = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters').Domain
    $result.DefaultGateway = $cfg.IPv4DefaultGateway.NextHop
    $result.DhcpServer = if ($adapter.DHCPEnabled) { $adapter.DHCPServer } else { 'static address' }
    $result.ServerTcp13000 = (Test-NetConnection -ComputerName $ServerAddress -Port 13000 -WarningAction SilentlyContinue).TcpTestSucceeded
}

if ('Owner' -in $Probe) {
    $id = [System.Security.Principal.WindowsIdentity]::GetCurrent()
    $names = $id.Groups | ForEach-Object {
        try { $_.Translate([System.Security.Principal.NTAccount]).Value } catch { $null }
    }
    $result.LoggedOnUser = $id.Name
    $result.ProfileGroups = ($ProfileGroup | Where-Object { $g = $_; $names | Where-Object { $_ -like "*\$g" } }) -join ', '
    $result.Note = 'KSC profile rules by device owner use the owner recorded in KSC, not necessarily the logged-on user.'
}

[pscustomobject]$result
