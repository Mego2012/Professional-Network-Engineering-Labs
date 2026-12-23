<#
.SYNOPSIS
    BENIGN beacon simulator for lab 03-04 / 03-06. Not malware.
.DESCRIPTION
    Sends an HTTP GET to a lab-only URL every -IntervalSeconds for -Minutes, the way
    command-and-control "beacons" check in. It sends only the computer name and a counter, reads
    nothing, downloads nothing and runs nothing. The target must be a lab address/name;
    the script refuses other hosts.
.EXAMPLE
    .\Start-LabBeaconSimulator.ps1 -Url http://updates.badcdn.lab.example.com:8080/ping -Minutes 15
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$Url = 'http://updates.badcdn.lab.example.com:8080/ping',
    [int]$IntervalSeconds = 30,
    [int]$Minutes = 15
)

$uri = [uri]$Url
if ($uri.Host -notlike '*.lab.example.com' -and $uri.Host -notlike '10.0.10.*') {
    throw "Refusing non-lab target '$($uri.Host)'. Use a *.lab.example.com name or a 10.0.10.x address."
}
if ($PSCmdlet.ShouldProcess($Url, "Beacon every $IntervalSeconds s for $Minutes min")) {
    $end = (Get-Date).AddMinutes($Minutes)
    $n = 0
    while ((Get-Date) -lt $end) {
        $n++
        try {
            Invoke-WebRequest -Uri "$Url`?id=$env:COMPUTERNAME&n=$n" -UseBasicParsing -TimeoutSec 5 | Out-Null
        } catch {
            Write-Verbose "Beacon $n failed: $($_.Exception.Message)"
        }
        Start-Sleep -Seconds $IntervalSeconds
    }
}
