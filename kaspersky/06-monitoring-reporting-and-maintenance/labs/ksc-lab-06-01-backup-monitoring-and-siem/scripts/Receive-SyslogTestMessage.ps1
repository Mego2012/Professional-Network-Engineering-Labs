<#
.SYNOPSIS
    Minimal syslog receiver (TCP or UDP) to verify that Kaspersky Security Center exports
    events before a real SIEM is connected.

.DESCRIPTION
    Lab tool, not a SIEM. Listens on the given port for -DurationSeconds or until -MaxMessages
    messages are received, prints each message with sender and arrival time, and optionally
    appends them to a file. TCP messages are read line by line (newline framing); messages
    using RFC 6587 octet-counting framing are printed with their length prefix.
    With -OpenFirewall the script creates a temporary inbound rule scoped to the
    Administration Server and removes it on exit (supports -WhatIf).

.PARAMETER Protocol
    TCP or UDP - must match the KSC SIEM export setting.

.PARAMETER Port
    Listening port (lab: 1514, avoids needing the privileged port 514 conventions).

.PARAMETER AllowedSender
    Address allowed in the temporary firewall rule (KSC01).

.PARAMETER OutFile
    Optional file to append received messages to.

.EXAMPLE
    .\Receive-SyslogTestMessage.ps1 -Protocol TCP -Port 1514 -OpenFirewall -DurationSeconds 300

.NOTES
    Lab: ksc-lab-06-01-backup-monitoring-and-siem. Validation status: static review.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateSet('TCP', 'UDP')]
    [string]$Protocol = 'TCP',
    [ValidateRange(1, 65535)]
    [int]$Port = 1514,
    [string]$AllowedSender = '10.0.100.20',
    [ValidateRange(10, 86400)]
    [int]$DurationSeconds = 300,
    [ValidateRange(1, 100000)]
    [int]$MaxMessages = 50,
    [string]$OutFile,
    [switch]$OpenFirewall
)

$ErrorActionPreference = 'Stop'
$ruleName = "Lab syslog receiver $Protocol $Port"
$count = 0
$deadline = (Get-Date).AddSeconds($DurationSeconds)

function Write-SyslogLine {
    param([string]$From, [string]$Message)
    $line = '{0:s}  {1,-15}  {2}' -f (Get-Date), $From, $Message.TrimEnd()
    Write-Output $line
    if ($OutFile) { Add-Content -LiteralPath $OutFile -Value $line -Encoding UTF8 }
}

if ($OpenFirewall -and $PSCmdlet.ShouldProcess($ruleName, "Allow inbound $Protocol $Port from $AllowedSender")) {
    New-NetFirewallRule -DisplayName $ruleName -Direction Inbound -Action Allow -Protocol $Protocol `
        -LocalPort $Port -RemoteAddress $AllowedSender -Profile Domain | Out-Null
}
if (-not $PSCmdlet.ShouldProcess("0.0.0.0:$Port/$Protocol", 'Listen for syslog messages')) { return }

Write-Output "Listening on $Protocol/$Port until $deadline or $MaxMessages messages (Ctrl+C to stop)..."
try {
    if ($Protocol -eq 'UDP') {
        $udp = [System.Net.Sockets.UdpClient]::new($Port)
        $udp.Client.ReceiveTimeout = 1000
        try {
            while ((Get-Date) -lt $deadline -and $count -lt $MaxMessages) {
                $remote = [System.Net.IPEndPoint]::new([System.Net.IPAddress]::Any, 0)
                try { $bytes = $udp.Receive([ref]$remote) }
                catch [System.Net.Sockets.SocketException] { continue }
                Write-SyslogLine -From $remote.Address.ToString() -Message ([System.Text.Encoding]::UTF8.GetString($bytes))
                $count++
            }
        }
        finally { $udp.Close() }
    }
    else {
        $listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Any, $Port)
        $listener.Start()
        try {
            while ((Get-Date) -lt $deadline -and $count -lt $MaxMessages) {
                if (-not $listener.Pending()) { Start-Sleep -Milliseconds 250; continue }
                $client = $listener.AcceptTcpClient()
                $from = ([System.Net.IPEndPoint]$client.Client.RemoteEndPoint).Address.ToString()
                $reader = [System.IO.StreamReader]::new($client.GetStream(), [System.Text.Encoding]::UTF8)
                $client.ReceiveTimeout = 2000
                try {
                    while ((Get-Date) -lt $deadline -and $count -lt $MaxMessages) {
                        $line = $reader.ReadLine()
                        if ($null -eq $line) { break }
                        if ($line.Trim()) { Write-SyslogLine -From $from -Message $line; $count++ }
                    }
                }
                catch [System.IO.IOException] { Write-Verbose 'Read timeout; waiting for the next connection.' }
                finally { $reader.Dispose(); $client.Dispose() }
            }
        }
        finally { $listener.Stop() }
    }
}
finally {
    if ($OpenFirewall -and (Get-NetFirewallRule -DisplayName $ruleName -ErrorAction SilentlyContinue)) {
        Remove-NetFirewallRule -DisplayName $ruleName
    }
    Write-Output "Received $count message(s)."
}
