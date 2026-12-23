<#
.SYNOPSIS
    Read-only checks for lab 02-03: object storage TLS endpoint, SOBR layout, restore points and copy/offload sessions.

.DESCRIPTION
    Runs on VBR01. Reads the TLS certificate presented by the S3 endpoint (the certificate is only inspected,
    no data is sent), compares its SHA-1 thumbprint with -ExpectedThumbprint if given, then lists the
    scale-out repository extents, its capacity extent, the newest restore points of the lab job and the
    sessions of the SOBR in the last 24 hours whose name contains "Offload" or "Copy".

.EXAMPLE
    .\Test-VbrCapacityTier.ps1 -ExpectedThumbprint '3F2A...91C0' | Format-Table -AutoSize

.NOTES
    Lab: vbr-lab-02-03-sobr-object-lock-capacity-tier. Validation status: static review (not executed).
    Cmdlets: Connect-VBRServer, Get-VBRBackupRepository -ScaleOut, Get-VBRCapacityExtent, Get-VBRBackup,
    Get-VBRRestorePoint, Get-VBRBackupSession, Disconnect-VBRServer.
    Session names for copy/offload ("<SOBR name> Offload") follow the v13 User Guide; adjust -SessionPattern
    if your build names them differently.
#>
[CmdletBinding()]
param(
    [string]$Endpoint = 'minio01.corp.example.com',
    [int]$Port = 9000,
    [string]$ExpectedThumbprint,
    [string]$ScaleOutName = 'SOBR-LAB',
    [string]$JobName = 'BJ-SOBR-APP01',
    [string]$SessionPattern = 'Offload|Copy'
)

$ErrorActionPreference = 'Stop'

function New-Result {
    param([string]$Check, [string]$Target, [bool]$Passed, [string]$Detail)
    [pscustomobject]@{ Check = $Check; Target = $Target; Passed = $Passed; Detail = $Detail }
}

# 1. TLS endpoint and certificate thumbprint (inspection only)
$client = New-Object System.Net.Sockets.TcpClient
try {
    $client.Connect($Endpoint, $Port)
    New-Result "TLS $Port" $Endpoint $true 'reachable'
    $callback = [System.Net.Security.RemoteCertificateValidationCallback] { param($s, $c, $ch, $e) $true }
    $ssl = New-Object System.Net.Security.SslStream($client.GetStream(), $false, $callback)
    $ssl.AuthenticateAsClient($Endpoint)
    $cert = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2($ssl.RemoteCertificate)
    $ok = if ($ExpectedThumbprint) { $cert.Thumbprint -eq ($ExpectedThumbprint -replace '[^0-9A-Fa-f]', '').ToUpper() } else { $true }
    New-Result 'Thumbprint' $Endpoint $ok ("{0} (expires {1:yyyy-MM-dd})" -f $cert.Thumbprint, $cert.NotAfter)
    $ssl.Dispose()
}
catch {
    New-Result "TLS $Port" $Endpoint $false $_.Exception.Message
}
finally {
    $client.Dispose()
}

# 2. Veeam side
Import-Module Veeam.Backup.PowerShell
Connect-VBRServer -Server localhost -Credential (Get-Credential -Message 'Veeam console account')
try {
    $sobr = Get-VBRBackupRepository -ScaleOut -Name $ScaleOutName -ErrorAction SilentlyContinue
    if (-not $sobr) {
        New-Result 'SOBR' $ScaleOutName $false 'not found'
        return
    }
    $extents = ($sobr.Extent | ForEach-Object { $_.Name }) -join ', '
    New-Result 'SOBR' $ScaleOutName $true "extents: $extents"

    $cap = Get-VBRCapacityExtent -Repository $sobr
    $capNames = ($cap | ForEach-Object { $_.Repository.Name }) -join ', '
    New-Result 'Capacity extent' $ScaleOutName ([bool]$cap) $(if ($cap) { $capNames } else { 'none' })

    $backup = Get-VBRBackup -Name $JobName -ErrorAction SilentlyContinue
    if ($backup) {
        $points = @(Get-VBRRestorePoint -Backup $backup | Sort-Object CreationTime -Descending)
        $newest = if ($points) { '{0:yyyy-MM-dd HH:mm}' -f $points[0].CreationTime } else { '-' }
        New-Result 'Restore points' $JobName ($points.Count -gt 0) ("{0} point(s), newest {1}" -f $points.Count, $newest)
    }
    else {
        New-Result 'Restore points' $JobName $false 'backup not found'
    }

    $since = (Get-Date).AddHours(-24)
    $sessions = @(Get-VBRBackupSession | Where-Object {
            $_.CreationTime -ge $since -and $_.JobName -match [regex]::Escape($ScaleOutName) -and $_.JobName -match $SessionPattern
        })
    New-Result 'Offload/copy sessions' $ScaleOutName ($sessions.Count -gt 0) ("{0} session(s) in 24 h" -f $sessions.Count)
}
finally {
    Disconnect-VBRServer
}
