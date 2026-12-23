<#
.SYNOPSIS
    Injects or restores the client-side faults of the Network Agent connectivity drill
    (ksc-lab-02-03). For isolated lab devices only.

.DESCRIPTION
    Faults:
      * NonTls14000   (CL01) - reconfigures Network Agent with klmover to the non-TLS port 14000
                               (-nossl -pn 14000), the "workaround" a technician applied when the
                               router ACL blocked 13000.
      * BlockUdp15000 (CL02) - adds an inbound Windows Firewall block rule for UDP 15000, the port on
                               which Network Agent receives management signals ("synchronize now",
                               start task) from the Administration Server.
    -Restore reverses the selected fault: klmover back to KSC01.corp.example.com over TLS (the
    default when -nossl is not given), or removal of the block rule.
    klmover needs local administrator rights. Switches follow the KSC 15.1 help topic
    "Connecting Network Agents to Administration Server by using the klmover utility".
    Supports -WhatIf / -Confirm.

.EXAMPLE
    .\Invoke-KscAgentConnectivityFault.ps1 -Fault NonTls14000 -WhatIf

.EXAMPLE
    .\Invoke-KscAgentConnectivityFault.ps1 -Fault BlockUdp15000 -Restore

.NOTES
    Lab: ksc-lab-02-03-agent-connectivity-troubleshooting. Validation status: static review.
    The cloned-image fault (CL03) is created by cloning a VM, not by this script.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateSet('NonTls14000', 'BlockUdp15000')]
    [string]$Fault,
    [switch]$Restore,
    [string]$ServerAddress = 'KSC01.corp.example.com',
    [string]$NetworkAgentFolder = (Join-Path -Path ${env:ProgramFiles(x86)} -ChildPath 'Kaspersky Lab\NetworkAgent')
)

#Requires -RunAsAdministrator
$ErrorActionPreference = 'Stop'
$ruleName = 'LAB FAULT - Block Network Agent UDP 15000'
$klmover = Join-Path -Path $NetworkAgentFolder -ChildPath 'klmover.exe'

switch ($Fault) {
    'NonTls14000' {
        if (-not (Test-Path -LiteralPath $klmover -PathType Leaf)) { throw "klmover.exe not found in $NetworkAgentFolder." }
        $argList = if ($Restore) { @('-address', $ServerAddress) } else { @('-address', $ServerAddress, '-nossl', '-pn', '14000') }
        if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, "klmover $($argList -join ' ')")) {
            & $klmover @argList
            Write-Output "klmover exit code: $LASTEXITCODE"
        }
    }
    'BlockUdp15000' {
        if ($Restore) {
            if ($PSCmdlet.ShouldProcess($ruleName, 'Remove firewall rule')) {
                Get-NetFirewallRule -DisplayName $ruleName -ErrorAction SilentlyContinue | Remove-NetFirewallRule
            }
        }
        elseif ($PSCmdlet.ShouldProcess($ruleName, 'Create inbound block rule UDP 15000')) {
            New-NetFirewallRule -DisplayName $ruleName -Direction Inbound -Protocol UDP -LocalPort 15000 `
                -Action Block -Profile Any | Out-Null
        }
    }
}
