<#
.SYNOPSIS
    Collects Kerberos diagnostics for one service SPN from a client (read-only).

.DESCRIPTION
    Checks DNS resolution of the service host, time offset to the domain controller, whether a
    KDC can be located, requests a service ticket for the SPN with klist and searches recent
    Kerberos failure events (4771, 4769 with non-zero status) on a domain controller.
    Prints one summary object; nothing is changed except the optional ticket purge.

.PARAMETER ServicePrincipalName
    SPN to test, for example HTTP/web.corp.example.com.

.PARAMETER DomainController
    DC used for time comparison and event queries.

.PARAMETER Hours
    How many hours of DC Security log to search (1-72).

.PARAMETER PurgeFirst
    Purge the current user's ticket cache before requesting the ticket.

.EXAMPLE
    .\Get-LabKerberosDiagnostic.ps1 -ServicePrincipalName HTTP/web.corp.example.com -DomainController DC01 -PurgeFirst

.NOTES
    Lab: win-lab-05-02-kerberos-spn-and-delegation. Reading the DC Security log requires
    Event Log Readers membership or administrative rights on the DC.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^[A-Za-z0-9]+/[A-Za-z0-9.-]+(:\d+)?$')]
    [string]$ServicePrincipalName,

    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$DomainController,

    [Parameter()]
    [ValidateRange(1, 72)]
    [int]$Hours = 1,

    [Parameter()]
    [switch]$PurgeFirst
)

$serviceHost = ($ServicePrincipalName.Split('/')[1]).Split(':')[0]
$summary = [ordered]@{
    ServicePrincipalName = $ServicePrincipalName
    HostResolvesTo       = $null
    TimeOffsetSeconds    = $null
    KdcLocated           = $false
    TicketObtained       = $false
    TicketEncryption     = $null
    RecentKdcFailures    = 0
}

try {
    $summary.HostResolvesTo = (Resolve-DnsName -Name $serviceHost -Type A -ErrorAction Stop |
            Where-Object -FilterScript { $_.Type -eq 'A' } | Select-Object -First 1).IPAddress
}
catch {
    Write-Warning -Message "DNS lookup for $serviceHost failed: $($_.Exception.Message)"
}

$stripchart = & w32tm.exe /stripchart /computer:$DomainController /samples:1 /dataonly 2>&1
$offsetLine = $stripchart | Select-String -Pattern '([+-]\d+\.\d+)s' | Select-Object -Last 1
if ($offsetLine) {
    $summary.TimeOffsetSeconds = [double]$offsetLine.Matches[0].Groups[1].Value
    if ([math]::Abs($summary.TimeOffsetSeconds) -gt 300) {
        Write-Warning -Message 'Clock offset exceeds 5 minutes: expect KRB_AP_ERR_SKEW (0x25).'
    }
}

$null = & nltest.exe "/dsgetdc:$env:USERDNSDOMAIN" /kdc 2>&1
$summary.KdcLocated = ($LASTEXITCODE -eq 0)

if ($PurgeFirst) {
    $null = & klist.exe purge
}
$klistOutput = & klist.exe get $ServicePrincipalName 2>&1
$summary.TicketObtained = ($LASTEXITCODE -eq 0)
$etypeLine = $klistOutput | Select-String -Pattern 'KerbTicket Encryption Type:\s*(.+)$' | Select-Object -Last 1
if ($etypeLine) {
    $summary.TicketEncryption = $etypeLine.Matches[0].Groups[1].Value.Trim()
}
if (-not $summary.TicketObtained) {
    Write-Warning -Message ("klist get failed: " + (($klistOutput | Out-String).Trim()))
}

try {
    $filter = @{ LogName = 'Security'; Id = 4771, 4769; StartTime = (Get-Date).AddHours(-$Hours) }
    $failures = Get-WinEvent -ComputerName $DomainController -FilterHashtable $filter -ErrorAction Stop |
        Where-Object -FilterScript {
            $xml = [xml]$_.ToXml()
            $status = ($xml.Event.EventData.Data | Where-Object -FilterScript { $_.Name -eq 'Status' }).'#text'
            $status -and $status -ne '0x0'
        }
    $summary.RecentKdcFailures = @($failures).Count
}
catch {
    Write-Verbose -Message "No matching events or no access to $DomainController Security log: $($_.Exception.Message)"
}

[pscustomobject]$summary
