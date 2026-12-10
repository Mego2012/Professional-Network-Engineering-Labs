<#
.SYNOPSIS
    Collects Kerberos, NETLOGON and time evidence for an authentication investigation (read-only).

.DESCRIPTION
    From the domain controller (-DomainController):
      - failed Kerberos events 4768 (TGT), 4769 (service ticket) and 4771 (pre-authentication)
        in the last -Minutes minutes, with the failure code translated (0x7 unknown server/SPN,
        0xE encryption type not supported, 0x18 bad password, 0x25 clock skew, ...);
      - NETLOGON 5722/5723/5805 (computer account authentication failures).
    From every computer in -ComputerName:
      - System log Kerberos client errors (Microsoft-Windows-Security-Kerberos), NETLOGON
        3210/5719 and Time-Service warnings;
      - the clock offset to the DC measured with w32tm /stripchart from the local computer;
      - Test-ComputerSecureChannel, when PowerShell remoting to that computer still works.
    Nothing is changed.

.PARAMETER DomainController
    Domain controller to query. Default: DC01.

.PARAMETER ComputerName
    Members to check, for example SRV01, SRV02 and CL01.

.PARAMETER Minutes
    Look-back window in minutes. Default: 60.

.EXAMPLE
    .\Get-LabAuthEvidence.ps1 -ComputerName SRV01, SRV02, CL01 -Minutes 30 | Format-Table -Wrap

.NOTES
    Lab: win-lab-05-02-03-authentication-failure-hunt. Run on DC01 or on CL01 with RSAT and rights
    to read the DC Security log (Event Log Readers).
#>
[CmdletBinding()]
param(
    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$DomainController = 'DC01',

    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string[]]$ComputerName,

    [Parameter()]
    [ValidateRange(5, 1440)]
    [int]$Minutes = 60
)

$codes = @{
    '0x6' = 'Client principal unknown'; '0x7' = 'Server principal unknown (missing SPN)'
    '0xe' = 'Encryption type not supported'; '0x12' = 'Account disabled, expired or locked out'
    '0x17' = 'Password expired'; '0x18' = 'Pre-authentication failed (bad password)'
    '0x1f' = 'Integrity check failed'; '0x25' = 'Clock skew too great'
}
$start = (Get-Date).AddMinutes(-$Minutes)

function Get-EventField {
    param($InputEvent)
    $data = @{}
    foreach ($d in ([xml]$InputEvent.ToXml()).Event.EventData.Data) { $data[$d.Name] = $d.'#text' }
    $data
}

# --- Domain controller ------------------------------------------------------------------------
$kdc = Get-WinEvent -ComputerName $DomainController -ErrorAction SilentlyContinue -FilterHashtable @{
    LogName = 'Security'; Id = 4768, 4769, 4771; StartTime = $start
}
foreach ($e in $kdc) {
    $f = Get-EventField -InputEvent $e
    $status = "$($f['Status'])".ToLower()
    if ($status -and $status -ne '0x0') {
        [pscustomobject]@{
            Source = $DomainController; Time = $e.TimeCreated; Event = $e.Id
            Detail = '{0} -> {1} from {2}: {3} ({4}), ticket enc {5}' -f $f['TargetUserName'], $f['ServiceName'],
            $f['IpAddress'], $status, $codes[$status], $f['TicketEncryptionType']
        }
    }
}
Get-WinEvent -ComputerName $DomainController -ErrorAction SilentlyContinue -FilterHashtable @{
    LogName = 'System'; ProviderName = 'NETLOGON'; Id = 5722, 5723, 5805; StartTime = $start
} | ForEach-Object {
    [pscustomobject]@{ Source = $DomainController; Time = $_.TimeCreated; Event = $_.Id; Detail = ($_.Message -split "`n")[0] }
}

# --- Members ------------------------------------------------------------------------------------
foreach ($computer in $ComputerName) {
    $system = Get-WinEvent -ComputerName $computer -ErrorAction SilentlyContinue -FilterHashtable @{
        LogName = 'System'; ProviderName = 'Microsoft-Windows-Security-Kerberos', 'NETLOGON', 'Microsoft-Windows-Time-Service'
        Level = 2, 3; StartTime = $start
    }
    foreach ($e in $system) {
        [pscustomobject]@{ Source = $computer; Time = $e.TimeCreated; Event = $e.Id; Detail = "$($e.ProviderName): $(($e.Message -split "`n")[0])" }
    }

    $offset = (& w32tm.exe /stripchart "/computer:$computer" /samples:1 /dataonly 2>&1 | Select-Object -Last 1)
    [pscustomobject]@{ Source = $computer; Time = Get-Date; Event = 'Clock'; Detail = "Offset seen from $env:COMPUTERNAME : $offset" }

    try {
        $sc = Invoke-Command -ComputerName $computer -ErrorAction Stop -ScriptBlock { Test-ComputerSecureChannel }
        [pscustomobject]@{ Source = $computer; Time = Get-Date; Event = 'SecureChannel'; Detail = "Test-ComputerSecureChannel = $sc" }
    }
    catch {
        [pscustomobject]@{ Source = $computer; Time = Get-Date; Event = 'SecureChannel'; Detail = "Remoting failed: $($_.Exception.Message)" }
    }
}
