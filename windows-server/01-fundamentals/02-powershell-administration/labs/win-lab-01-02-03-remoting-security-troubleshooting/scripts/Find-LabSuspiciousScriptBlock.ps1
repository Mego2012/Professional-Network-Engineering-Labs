<#
.SYNOPSIS
    Searches PowerShell script block logs (event 4104) for suspicious patterns and reassembles split blocks.

.DESCRIPTION
    Forensics task of lab win-lab-01-02-03-remoting-security-troubleshooting. Reads
    Microsoft-Windows-PowerShell/Operational event 4104 on one or more computers, joins multi-part script blocks
    (MessageNumber / MessageTotal share one ScriptBlock ID), and flags blocks that match indicators such as
    FromBase64String, -EncodedCommand, Invoke-Expression/IEX, DownloadString, Net.WebClient or AMSI tampering.
    PowerShell itself logs blocks it considers suspicious at level Warning even without full logging enabled;
    both levels are returned. Read-only.

.PARAMETER ComputerName
    Computers to search (default: local).

.PARAMETER Hours
    Look-back window. Default 24.

.PARAMETER Pattern
    Regular expressions to flag.

.EXAMPLE
    .\Find-LabSuspiciousScriptBlock.ps1 -ComputerName srv01.corp.example.com -Hours 4 | Format-List

.NOTES
    Lab: win-lab-01-02-03-remoting-security-troubleshooting. Validation status: static review - not executed.
#>
[CmdletBinding()]
param(
    [string[]]$ComputerName = @($env:COMPUTERNAME),

    [ValidateRange(1, 720)]
    [int]$Hours = 24,

    [string[]]$Pattern = @('FromBase64String', '-enc(odedcommand)?\b', 'Invoke-Expression', '\bIEX\b',
        'DownloadString', 'Net\.WebClient', 'AmsiUtils', 'lab-01-02-03 marker')
)

$filter = @{ LogName = 'Microsoft-Windows-PowerShell/Operational'; Id = 4104; StartTime = (Get-Date).AddHours(-$Hours) }
foreach ($c in $ComputerName) {
    try { $events = Get-WinEvent -ComputerName $c -FilterHashtable $filter -ErrorAction Stop }
    catch { Write-Warning "$c : $($_.Exception.Message)"; continue }

    # Properties: 0 MessageNumber, 1 MessageTotal, 2 ScriptBlockText, 3 ScriptBlockId, 4 Path
    $events | Group-Object { $_.Properties[3].Value } | ForEach-Object {
        $parts = $_.Group | Sort-Object { [int]$_.Properties[0].Value }
        $text = ($parts | ForEach-Object { $_.Properties[2].Value }) -join ''
        $hits = @($Pattern | Where-Object { $text -match $_ })
        if ($hits -or ($parts | Where-Object LevelDisplayName -EQ 'Warning')) {
            $first = $parts | Select-Object -First 1
            [pscustomobject]@{
                Computer      = $c
                TimeCreated   = $first.TimeCreated
                Level         = $first.LevelDisplayName
                User          = $first.UserId
                ScriptBlockId = $_.Name
                Parts         = "{0}/{1}" -f @($parts).Count, $first.Properties[1].Value
                Indicators    = $hits -join ', '
                Preview       = if ($text.Length -gt 300) { $text.Substring(0, 300) + '...' } else { $text }
            }
        }
    } | Sort-Object TimeCreated
}
