<#
.SYNOPSIS
    Minimal SMTP sink for the lab: accepts mail from the Kaspersky Security Center Administration
    Server and saves every message as an .eml file, so notifications and emailed reports can be
    tested without a real mail system.

.DESCRIPTION
    Lab tool, not a mail server. Implements just enough of SMTP (RFC 5321) for one client at a
    time: greeting, EHLO/HELO, MAIL FROM, RCPT TO, DATA (terminated by a line with a single dot),
    RSET, NOOP and QUIT. No authentication and no TLS - configure KSC notification settings
    without authentication/TLS for this lab only. Opens a temporary inbound firewall rule scoped
    to the Administration Server and removes it when the script stops. Supports -WhatIf.

.PARAMETER Port
    Listening port (default 25).

.PARAMETER AllowedSender
    Address allowed in the temporary firewall rule (KSC01).

.PARAMETER MailFolder
    Folder for the received .eml files.

.PARAMETER DurationSeconds
    Stop automatically after this many seconds.

.EXAMPLE
    .\Start-LabSmtpSink.ps1 -DurationSeconds 3600

.NOTES
    Lab: ksc-lab-06-02-device-status-notifications-and-maintenance. Validation status: static review.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateRange(1, 65535)]
    [int]$Port = 25,
    [string]$AllowedSender = '10.0.100.20',
    [string]$MailFolder = 'C:\LabMail',
    [ValidateRange(10, 86400)]
    [int]$DurationSeconds = 3600
)

#Requires -RunAsAdministrator
$ErrorActionPreference = 'Stop'
$ruleName = "Lab SMTP sink TCP $Port"
if (-not $PSCmdlet.ShouldProcess("0.0.0.0:$Port", "Accept SMTP from $AllowedSender and save mail to $MailFolder")) { return }

New-Item -Path $MailFolder -ItemType Directory -Force | Out-Null
New-NetFirewallRule -DisplayName $ruleName -Direction Inbound -Protocol TCP -LocalPort $Port `
    -RemoteAddress $AllowedSender -Action Allow -Profile Domain | Out-Null

$listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Any, $Port)
$deadline = (Get-Date).AddSeconds($DurationSeconds)
$saved = 0
try {
    $listener.Start()
    Write-Output "SMTP sink listening on TCP $Port until $deadline (Ctrl+C to stop)."
    while ((Get-Date) -lt $deadline) {
        if (-not $listener.Pending()) { Start-Sleep -Milliseconds 250; continue }
        $client = $listener.AcceptTcpClient()
        $client.ReceiveTimeout = 30000
        $stream = $client.GetStream()
        $reader = [System.IO.StreamReader]::new($stream, [System.Text.Encoding]::ASCII)
        $writer = [System.IO.StreamWriter]::new($stream, [System.Text.Encoding]::ASCII)
        $writer.NewLine = "`r`n"
        $writer.AutoFlush = $true
        $from = ''
        $rcpt = [System.Collections.Generic.List[string]]::new()
        try {
            $writer.WriteLine("220 $env:COMPUTERNAME lab SMTP sink ready")
            while ($true) {
                $line = $reader.ReadLine()
                if ($null -eq $line) { break }
                $verb = ($line -split ' ', 2)[0].ToUpperInvariant()
                switch -Regex ($verb) {
                    '^(EHLO|HELO)$' { $writer.WriteLine("250 $env:COMPUTERNAME") }
                    '^MAIL$' { $from = ($line -replace '^MAIL FROM:\s*', '').Trim(); $writer.WriteLine('250 OK') }
                    '^RCPT$' { $rcpt.Add(($line -replace '^RCPT TO:\s*', '').Trim()); $writer.WriteLine('250 OK') }
                    '^DATA$' {
                        $writer.WriteLine('354 End data with <CR><LF>.<CR><LF>')
                        $body = [System.Text.StringBuilder]::new()
                        while ($true) {
                            $d = $reader.ReadLine()
                            if ($null -eq $d -or $d -eq '.') { break }
                            if ($d.StartsWith('..')) { $d = $d.Substring(1) }
                            [void]$body.AppendLine($d)
                        }
                        $saved++
                        $file = Join-Path -Path $MailFolder -ChildPath ('{0:yyyyMMdd-HHmmss}-{1:D3}.eml' -f (Get-Date), $saved)
                        Set-Content -LiteralPath $file -Value $body.ToString() -Encoding UTF8
                        Write-Output ('{0:s} mail from {1} to {2} saved as {3}' -f (Get-Date), $from, ($rcpt -join ','), $file)
                        $rcpt.Clear()
                        $writer.WriteLine('250 OK message accepted')
                    }
                    '^(RSET|NOOP)$' { $rcpt.Clear(); $writer.WriteLine('250 OK') }
                    '^QUIT$' { $writer.WriteLine('221 Bye'); break }
                    default { $writer.WriteLine('502 Command not implemented') }
                }
                if ($verb -eq 'QUIT') { break }
            }
        }
        catch [System.IO.IOException] { Write-Verbose 'Client timeout.' }
        finally { $reader.Dispose(); $writer.Dispose(); $client.Dispose() }
    }
}
finally {
    $listener.Stop()
    Get-NetFirewallRule -DisplayName $ruleName -ErrorAction SilentlyContinue | Remove-NetFirewallRule
    Write-Output "Stopped. $saved message(s) saved in $MailFolder."
}
