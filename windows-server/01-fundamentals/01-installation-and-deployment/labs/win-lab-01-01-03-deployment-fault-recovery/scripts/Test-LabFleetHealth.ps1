<#
.SYNOPSIS
    Read-only deployment health check for the lab fleet: reachability, WinRM HTTP/HTTPS, identity and payloads.

.DESCRIPTION
    Implements the triage step of lab win-lab-01-01-03-deployment-fault-recovery. For every target it reports:
      Ping, TCP 5985, TCP 5986, HTTPS certificate subject (read with SkipCA/SkipCN so the mismatch is visible),
      remote computer name (does the name answer as itself?), machine SID, features whose payload is Removed
      and whether a reboot is pending. Duplicate machine SIDs across targets are flagged at the end.
    The script changes nothing; it has no -WhatIf because it performs no changes.

.PARAMETER ComputerName
    Targets. Default SRV02, SRV03, SRV04.

.PARAMETER Credential
    Local Administrator credential valid on the targets.

.EXAMPLE
    .\Test-LabFleetHealth.ps1 -Credential (Get-Credential .\Administrator) | Format-Table -AutoSize

.NOTES
    Lab: win-lab-01-01-03-deployment-fault-recovery. Validation status: static review - not executed.
#>
[CmdletBinding()]
param(
    [ValidateNotNullOrEmpty()]
    [string[]]$ComputerName = @('SRV02', 'SRV03', 'SRV04'),

    [Parameter(Mandatory)]
    [System.Management.Automation.PSCredential]
    [System.Management.Automation.Credential()]
    $Credential
)

$probe = {
    $sid = (Get-CimInstance -ClassName Win32_UserAccount -Filter "LocalAccount=True AND SID LIKE '%-500'").SID -replace '-500$'
    $removed = (Get-WindowsFeature | Where-Object InstallState -EQ 'Removed').Name -join ';'
    $pending = (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending') -or
               (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired')
    [pscustomobject]@{ ReportedName = $env:COMPUTERNAME; MachineSid = $sid; RemovedPayload = $removed; RebootPending = $pending }
}

$rows = foreach ($c in $ComputerName) {
    $row = [ordered]@{ Target = $c; Ping = $false; Http5985 = $false; Https5986 = $false; HttpsCertName = ''
        ReportedName = ''; MachineSid = ''; RemovedPayload = ''; RebootPending = ''; Error = '' }
    $row.Ping = Test-Connection -ComputerName $c -Count 1 -Quiet
    $row.Http5985 = (Test-NetConnection -ComputerName $c -Port 5985 -WarningAction SilentlyContinue).TcpTestSucceeded
    $row.Https5986 = (Test-NetConnection -ComputerName $c -Port 5986 -WarningAction SilentlyContinue).TcpTestSucceeded
    if ($row.Https5986) {
        try {
            $tcp = [Net.Sockets.TcpClient]::new($c, 5986)
            $ssl = [Net.Security.SslStream]::new($tcp.GetStream(), $false, { $true })
            $ssl.AuthenticateAsClient($c)
            $row.HttpsCertName = $ssl.RemoteCertificate.Subject
            $ssl.Dispose(); $tcp.Dispose()
        }
        catch { $row.HttpsCertName = "TLS error: $($_.Exception.Message)" }
    }
    if ($row.Http5985) {
        try {
            $r = Invoke-Command -ComputerName $c -Credential $Credential -ScriptBlock $probe -ErrorAction Stop
            $row.ReportedName = $r.ReportedName; $row.MachineSid = $r.MachineSid
            $row.RemovedPayload = $r.RemovedPayload; $row.RebootPending = $r.RebootPending
        }
        catch { $row.Error = $_.Exception.Message }
    }
    [pscustomobject]$row
}

$rows
$dupes = $rows | Where-Object MachineSid | Group-Object MachineSid | Where-Object Count -GT 1
foreach ($d in $dupes) {
    Write-Warning ("Duplicate machine SID {0} on: {1}" -f $d.Name, ($d.Group.Target -join ', '))
}
$mismatch = $rows | Where-Object { $_.ReportedName -and $_.ReportedName -ne $_.Target }
foreach ($m in $mismatch) {
    Write-Warning ("{0} answered as {1} - name/IP conflict or stale name resolution" -f $m.Target, $m.ReportedName)
}
