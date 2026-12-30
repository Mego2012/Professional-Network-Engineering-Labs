<#
.SYNOPSIS
    Veeam Recovery Orchestrator custom script step: point a DNS A record at the recovered machine.

.DESCRIPTION
    Upload this script in Orchestrator (Administration -> Plan Steps -> Add, type Custom Script) and add it to the
    Post-plan steps group or to the group of the machine. Map the step parameters to Orchestrator parameter variables:
        -VmName    %source_vm_name%     (the production name, e.g. APP01)
        -TargetIp  %target_vm_ip%       (IP of the recovered/replica machine after re-IP)
        -TestMode  %plan_test_mode%     (True during DataLab tests)
    Execution location: the Veeam Backup & Replication server (default) or the Orchestrator server - the account
    that runs it needs DnsAdmins rights on the DNS server (use the step's Windows Credentials parameter; never put
    a password in the script).

    Behaviour
      - In DataLab tests (TestMode True) the production DNS zone is never changed; the script only reports.
      - Otherwise it replaces the A record of <VmName>.<Zone> with TargetIp (TTL 300 s), keeps the old value in the
        output for the undo/failback step, and verifies the result. -WhatIf shows what would change.
      - Exit code 1 on failure so that a step marked Critical halts the plan.

.EXAMPLE
    .\Update-DrDnsRecord.ps1 -VmName APP01 -TargetIp 10.1.100.51 -WhatIf
    .\Update-DrDnsRecord.ps1 -VmName APP01 -TargetIp 10.0.100.51 -Reason Failback

.NOTES
    Static review only - requires the DnsServer PowerShell module (RSAT DNS tools); not executed here.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][ValidatePattern('^[A-Za-z0-9-]{1,63}$')][string]$VmName,
    [Parameter(Mandatory)][ValidateScript({ [System.Net.IPAddress]::TryParse($_, [ref]$null) })][string]$TargetIp,
    [string]$TestMode = 'False',
    [string]$Zone = 'corp.example.com',
    [string]$DnsServer = 'dc01.corp.example.com',
    [ValidateSet('Failover', 'Failback', 'Undo')][string]$Reason = 'Failover'
)

$ErrorActionPreference = 'Stop'
try {
    Import-Module DnsServer
    $current = Get-DnsServerResourceRecord -ComputerName $DnsServer -ZoneName $Zone -Name $VmName -RRType A -ErrorAction SilentlyContinue
    $old = if ($current) { ($current | ForEach-Object { $_.RecordData.IPv4Address.IPAddressToString }) -join ',' } else { '<none>' }
    Write-Output "[$Reason] $VmName.$Zone currently $old; target $TargetIp"

    if ($TestMode -eq 'True') {
        Write-Output 'DataLab test run: production DNS left unchanged.'
        exit 0
    }
    if ($old -eq $TargetIp) {
        Write-Output 'Record already correct - nothing to do.'
        exit 0
    }
    if ($PSCmdlet.ShouldProcess("$VmName.$Zone on $DnsServer", "set A record to $TargetIp (was $old)")) {
        if ($current) {
            $current | Remove-DnsServerResourceRecord -ComputerName $DnsServer -ZoneName $Zone -Force
        }
        Add-DnsServerResourceRecordA -ComputerName $DnsServer -ZoneName $Zone -Name $VmName -IPv4Address $TargetIp `
            -TimeToLive (New-TimeSpan -Seconds 300)
        $check = Get-DnsServerResourceRecord -ComputerName $DnsServer -ZoneName $Zone -Name $VmName -RRType A
        $now = ($check | ForEach-Object { $_.RecordData.IPv4Address.IPAddressToString }) -join ','
        if ($now -ne $TargetIp) { throw "verification failed: record is $now" }
        Write-Output "Updated: $VmName.$Zone $old -> $now (TTL 300 s). Keep '$old' for failback."
    }
    exit 0
}
catch {
    Write-Output "ERROR: $($_.Exception.Message)"
    exit 1
}
