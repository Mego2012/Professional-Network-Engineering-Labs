<#
.SYNOPSIS
    Runs a minimal HTTP test site on DC01 that answers for several host names, so KES Web Control
    rules (by URL address) and KES Firewall application rules can be tested without Internet access.

.DESCRIPTION
    Uses System.Net.HttpListener on the given port (default 8088) with the prefix http://+:<port>/.
    Every request gets a small HTML page that names the host header and path, so the client can tell
    which rule was hit. Opens a temporary inbound firewall rule scoped to the client subnet and removes
    it when the script stops (Ctrl+C or -DurationSeconds). Run elevated on DC01.
    Create DNS records for the host names first (see the lab README, Task 1).

.PARAMETER Port
    TCP port to listen on.

.PARAMETER AllowedSubnet
    Remote addresses allowed by the temporary firewall rule.

.PARAMETER DurationSeconds
    Stop automatically after this many seconds (0 = until Ctrl+C).

.EXAMPLE
    .\Start-LabWebControlTestSite.ps1 -WhatIf

.EXAMPLE
    .\Start-LabWebControlTestSite.ps1 -DurationSeconds 3600

.NOTES
    Lab: ksc-lab-04-02-web-device-app-control-rollout. Validation status: static review.
    Plain HTTP on purpose: KES Web Control can inspect URLs of HTTPS sites only with encrypted
    connection scanning enabled; this lab keeps the test simple.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateRange(1024, 65535)]
    [int]$Port = 8088,
    [string]$AllowedSubnet = '10.0.10.0/24',
    [ValidateRange(0, 86400)]
    [int]$DurationSeconds = 0
)

#Requires -RunAsAdministrator
$ErrorActionPreference = 'Stop'
$ruleName = "Lab web control test site TCP $Port"

if (-not $PSCmdlet.ShouldProcess("http://+:$Port/", "Start test site and allow TCP $Port from $AllowedSubnet")) { return }

New-NetFirewallRule -DisplayName $ruleName -Direction Inbound -Protocol TCP -LocalPort $Port `
    -RemoteAddress $AllowedSubnet -Action Allow -Profile Domain | Out-Null

$listener = [System.Net.HttpListener]::new()
$listener.Prefixes.Add("http://+:$Port/")
$deadline = if ($DurationSeconds -gt 0) { (Get-Date).AddSeconds($DurationSeconds) } else { [datetime]::MaxValue }

try {
    $listener.Start()
    Write-Output "Listening on TCP $Port. Press Ctrl+C to stop."
    while ((Get-Date) -lt $deadline) {
        $async = $listener.BeginGetContext($null, $null)
        while (-not $async.AsyncWaitHandle.WaitOne(1000)) {
            if ((Get-Date) -ge $deadline) { break }
        }
        if (-not $async.IsCompleted) { break }
        $ctx = $listener.EndGetContext($async)
        $hostHeader = $ctx.Request.UserHostName
        $path = $ctx.Request.Url.AbsolutePath
        $body = "<html><body><h1>Lab test site</h1><p>Host: $hostHeader</p><p>Path: $path</p></body></html>"
        $bytes = [System.Text.Encoding]::UTF8.GetBytes($body)
        $ctx.Response.ContentType = 'text/html; charset=utf-8'
        $ctx.Response.ContentLength64 = $bytes.Length
        $ctx.Response.OutputStream.Write($bytes, 0, $bytes.Length)
        $ctx.Response.Close()
        Write-Output ('{0:HH:mm:ss} {1} {2}{3}' -f (Get-Date), $ctx.Request.RemoteEndPoint.Address, $hostHeader, $path)
    }
}
finally {
    if ($listener.IsListening) { $listener.Stop() }
    $listener.Close()
    Get-NetFirewallRule -DisplayName $ruleName -ErrorAction SilentlyContinue | Remove-NetFirewallRule
    Write-Output 'Stopped and removed the temporary firewall rule.'
}
