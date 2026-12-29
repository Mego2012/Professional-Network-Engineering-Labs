#Requires -Version 5.1
<#
.SYNOPSIS
    Query matrix for lab 03-01-05. Run on CL01 (HQ) and CL02 (BRANCH); compares answers from SRV-DNS02 with the
    expected values for the client's site and prints PASS/FAIL per check.

.EXAMPLE
    .\Test-DnsPolicyMatrix.ps1 -Site Branch

.NOTES
    Lab: win-lab-03-01-05-dns-policy-fault-hunt. Read-only. Static review only - not executed by the authors.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateSet('HQ', 'Branch')][string]$Site,
    [string]$Server = '10.0.100.13',
    [int]$BurstCount = 30
)

$expectedWww = @{ HQ = '10.0.100.21'; Branch = '10.0.100.22' }[$Site]
$checks = @(
    @{ Name = "www.app.example.com -> $expectedWww"; Query = 'www.app.example.com'; Expect = $expectedWww },
    @{ Name = 'partner.example.net resolves'; Query = 'partner.example.net'; Expect = '10.0.100.30' },
    @{ Name = 'dc01.corp.example.com via recursion'; Query = 'dc01.corp.example.com'; Expect = '10.0.100.10' },
    @{ Name = 'tracker.ads.example.net is blocked'; Query = 'tracker.ads.example.net'; Expect = $null }
)

foreach ($c in $checks) {
    $ans = Resolve-DnsName -Name $c.Query -Server $Server -Type A -DnsOnly -QuickTimeout -ErrorAction SilentlyContinue |
        Where-Object Type -eq 'A' | Select-Object -ExpandProperty IPAddress -First 1
    $ok = if ($null -eq $c.Expect) { -not $ans } else { $ans -eq $c.Expect }
    [pscustomobject]@{ Check = $c.Name; Answer = $(if ($ans) { $ans } else { '(none)' }); Result = @('FAIL', 'PASS')[[int]$ok] }
}

$fail = 0
1..$BurstCount | ForEach-Object {
    if (-not (Resolve-DnsName -Name www.app.example.com -Server $Server -DnsOnly -QuickTimeout -ErrorAction SilentlyContinue)) { $fail++ }
}
[pscustomobject]@{ Check = "Burst of $BurstCount queries"; Answer = "$fail failed"; Result = @('FAIL', 'PASS')[[int]($fail -eq 0)] }
