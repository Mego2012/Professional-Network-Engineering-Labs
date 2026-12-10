<#
.SYNOPSIS
    Summarises NTLM usage from NTLM audit events and logon events (read-only).

.DESCRIPTION
    Reads, from each computer in -ComputerName:
      - Microsoft-Windows-NTLM/Operational audit events 8001-8004 and block events 4001-4004
        (written when the "Network security: Restrict NTLM" audit or deny policies are set);
      - Security event 4624 with AuthenticationPackageName = NTLM, including the NTLM version
        (LmPackageName: NTLM V1 or NTLM V2).
    Results are grouped by computer, event, account, client workstation and NTLM version so the
    remaining NTLM dependencies can be fixed (or added as exceptions) before NTLM is restricted.

.PARAMETER ComputerName
    Computers to query, for example DC01 and SRV01.

.PARAMETER Hours
    Look-back window. Default: 24.

.EXAMPLE
    .\Get-LabNtlmUsageReport.ps1 -ComputerName DC01, SRV01, SRV02 -Hours 4 | Format-Table -AutoSize

.NOTES
    Lab: win-lab-05-02-02-password-policy-and-ntlm-restriction. Requires remote event log access.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string[]]$ComputerName,

    [Parameter()]
    [ValidateRange(1, 720)]
    [int]$Hours = 24
)

$start = (Get-Date).AddHours(-$Hours)
$rows = foreach ($computer in $ComputerName) {
    $ntlm = Get-WinEvent -ComputerName $computer -ErrorAction SilentlyContinue -FilterHashtable @{
        LogName = 'Microsoft-Windows-NTLM/Operational'; Id = 8001, 8002, 8003, 8004, 4001, 4002, 4003, 4004; StartTime = $start
    }
    foreach ($e in $ntlm) {
        $data = @{}
        foreach ($d in ([xml]$e.ToXml()).Event.EventData.Data) { $data[$d.Name] = $d.'#text' }
        [pscustomobject]@{
            Computer    = $computer
            EventId     = $e.Id
            Kind        = if ($e.Id -ge 8000) { 'Audit' } else { 'BLOCKED' }
            Account     = $(if ($data['UserName']) { $data['UserName'] } else { $data['ClientUserName'] })
            Workstation = $data['WorkstationName']
            Target      = $(if ($data['TargetName']) { $data['TargetName'] } else { $data['SChannelName'] })
            NtlmVersion = ''
        }
    }

    $logons = Get-WinEvent -ComputerName $computer -ErrorAction SilentlyContinue -FilterHashtable @{
        LogName = 'Security'; Id = 4624; StartTime = $start
    }
    foreach ($e in $logons) {
        $data = @{}
        foreach ($d in ([xml]$e.ToXml()).Event.EventData.Data) { $data[$d.Name] = $d.'#text' }
        if ($data['AuthenticationPackageName'] -eq 'NTLM' -and $data['TargetUserName'] -ne 'ANONYMOUS LOGON') {
            [pscustomobject]@{
                Computer    = $computer
                EventId     = 4624
                Kind        = 'Logon'
                Account     = "$($data['TargetDomainName'])\$($data['TargetUserName'])"
                Workstation = $data['WorkstationName']
                Target      = $data['IpAddress']
                NtlmVersion = $data['LmPackageName']
            }
        }
    }
}

$rows | Group-Object -Property Computer, EventId, Kind, Account, Workstation, NtlmVersion |
    ForEach-Object {
        $first = $_.Group[0]
        [pscustomobject]@{
            Computer = $first.Computer; EventId = $first.EventId; Kind = $first.Kind; Account = $first.Account
            Workstation = $first.Workstation; Target = $first.Target; NtlmVersion = $first.NtlmVersion; Count = $_.Count
        }
    } | Sort-Object -Property Count -Descending
