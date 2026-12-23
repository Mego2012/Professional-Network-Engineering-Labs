<#
.SYNOPSIS
    Tests the TCP flows that a Kaspersky Security Center hierarchy with a separate Web Console
    host needs, and compares each result with the expected design (allowed or blocked).

.DESCRIPTION
    Read-only. Runs Test-NetConnection for a role-specific list of flows and prints one row per
    flow with Expected (Open/Closed), Actual and a PASS/FAIL verdict. Flows that the design
    deliberately blocks (for example the MMC console port from the Web Console host) are listed
    with Expected = Closed, so a firewall that is too open also shows up as FAIL.

    Roles and flows (ports from the KSC 15.1 "Ports used by Kaspersky Security Center" article):
      * WEB01     - Web Console host: KSC01 TCP 13299 (Web Console / OpenAPI) open,
                    KSC01 TCP 13291 (Administration Console) closed.
      * KSC02     - Secondary Administration Server: KSC01 TCP 13000 open, KSC01 TCP 13291 closed.
      * CL01      - HQ client: KSC01 TCP 13000 open, WEB01 TCP 8080 open, KSC01 TCP 13299 closed.
      * BR1-CL01  - Branch client: KSC02 TCP 13000 open, KSC01 TCP 13000 closed (R1 ACL).

.PARAMETER Role
    Which device the script runs on.

.PARAMETER DomainSuffix
    DNS suffix appended to the host names.

.EXAMPLE
    .\Test-KscHierarchyConnectivity.ps1 -Role WEB01 | Format-Table -AutoSize

.NOTES
    Lab: ksc-lab-01-02-web-console-hierarchy-virtual-servers. Validation status: static review.
    Test-NetConnection waits for a timeout on filtered ports; a full run can take a minute.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidateSet('WEB01', 'KSC02', 'CL01', 'BR1-CL01')]
    [string]$Role,
    [string]$DomainSuffix = 'corp.example.com'
)

$ErrorActionPreference = 'Stop'

$flows = @{
    'WEB01'    = @(
        @{ Target = 'KSC01'; Port = 13299; Expected = 'Open'; Purpose = 'Web Console service to Administration Server (OpenAPI)' }
        @{ Target = 'KSC01'; Port = 13291; Expected = 'Closed'; Purpose = 'MMC console port is scoped to KSC01 management only' }
    )
    'KSC02'    = @(
        @{ Target = 'KSC01'; Port = 13000; Expected = 'Open'; Purpose = 'Secondary to primary Administration Server (TLS)' }
        @{ Target = 'KSC01'; Port = 13291; Expected = 'Closed'; Purpose = 'Branch must not reach the MMC console port' }
    )
    'CL01'     = @(
        @{ Target = 'KSC01'; Port = 13000; Expected = 'Open'; Purpose = 'Network Agent to Administration Server (TLS)' }
        @{ Target = 'WEB01'; Port = 8080; Expected = 'Open'; Purpose = 'Browser to KSC Web Console' }
        @{ Target = 'KSC01'; Port = 13299; Expected = 'Closed'; Purpose = 'OpenAPI only from WEB01' }
    )
    'BR1-CL01' = @(
        @{ Target = 'KSC02'; Port = 13000; Expected = 'Open'; Purpose = 'Branch agent to the secondary server' }
        @{ Target = 'KSC01'; Port = 13000; Expected = 'Closed'; Purpose = 'Branch agents must use KSC02, not the primary' }
    )
}

foreach ($f in $flows[$Role]) {
    $fqdn = '{0}.{1}' -f $f.Target, $DomainSuffix
    $tnc = Test-NetConnection -ComputerName $fqdn -Port $f.Port -WarningAction SilentlyContinue
    $actual = if ($tnc.TcpTestSucceeded) { 'Open' } else { 'Closed' }
    [pscustomobject]@{
        Source        = $env:COMPUTERNAME
        Target        = $fqdn
        RemoteAddress = $tnc.RemoteAddress
        Port          = $f.Port
        Expected      = $f.Expected
        Actual        = $actual
        Result        = if ($actual -eq $f.Expected) { 'PASS' } else { 'FAIL' }
        Purpose       = $f.Purpose
    }
}
