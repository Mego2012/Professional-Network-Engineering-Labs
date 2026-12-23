<#
.SYNOPSIS
    Checks, for every address in an IPv4 range, what Kaspersky Security Center IP range polling
    is likely to learn: does the host answer ICMP echo, does it have a PTR record, and does the
    PTR name resolve back to the same address.

.DESCRIPTION
    Read-only. Run on the Administration Server (KSC01) so the results reflect its view of the
    network. IP range polling relies on name resolution and reachability of the addresses; a host
    without a PTR record is typically shown by its address only, and a host that drops ICMP may
    not be found at all. See the KSC help topic on IP range polling for the exact method used by
    your version.

.PARAMETER Network
    First three octets of the /24, for example 10.0.10.

.PARAMETER First
    First host number to test.

.PARAMETER Last
    Last host number to test.

.EXAMPLE
    .\Test-KscIpRangeDiscoveryReadiness.ps1 -Network 10.0.10 -First 50 -Last 70 | Format-Table -AutoSize

.NOTES
    Lab: ksc-lab-02-02-ip-discovery-tagging-linux-agents. Validation status: static review.
#>
[CmdletBinding()]
param(
    [ValidatePattern('^\d{1,3}\.\d{1,3}\.\d{1,3}$')]
    [string]$Network = '10.0.10',
    [ValidateRange(1, 254)]
    [int]$First = 50,
    [ValidateRange(1, 254)]
    [int]$Last = 70
)

$ErrorActionPreference = 'Stop'
if ($Last -lt $First) { throw 'Last must be greater than or equal to First.' }

foreach ($n in $First..$Last) {
    $ip = "$Network.$n"
    $ping = Test-Connection -ComputerName $ip -Count 1 -Quiet -ErrorAction SilentlyContinue
    $ptr = $null
    $forwardOk = $false
    try {
        $ptr = (Resolve-DnsName -Name $ip -Type PTR -DnsOnly -ErrorAction Stop | Select-Object -First 1).NameHost
        if ($ptr) {
            $a = Resolve-DnsName -Name $ptr -Type A -DnsOnly -ErrorAction SilentlyContinue
            $forwardOk = [bool]($a | Where-Object IPAddress -EQ $ip)
        }
    }
    catch { $ptr = $null }

    if (-not $ping -and -not $ptr) { continue }   # nothing there, keep the output short

    $verdict = if ($ping -and $ptr -and $forwardOk) { 'OK' }
    elseif ($ping -and -not $ptr) { 'NO PTR - shown by IP only' }
    elseif ($ptr -and -not $forwardOk) { 'PTR/A mismatch' }
    elseif (-not $ping) { 'No ICMP reply' }
    else { 'Check' }

    [pscustomobject]@{
        Address   = $ip
        IcmpReply = $ping
        PtrName   = $ptr
        ForwardOk = $forwardOk
        Verdict   = $verdict
    }
}
