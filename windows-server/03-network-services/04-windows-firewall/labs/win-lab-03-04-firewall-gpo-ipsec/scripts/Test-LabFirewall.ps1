#Requires -Version 5.1
<#
.SYNOPSIS
    Read-only verification for lab win-lab-03-04-firewall-gpo-ipsec.

.DESCRIPTION
    Client mode (default): network profile, effective IPsec rules, connectivity
    to the application port, and quick-mode SAs to the server.
    Server mode (-ServerSide): effective Domain profile settings, the application
    rule and its security filter, and the last blocked entries in pfirewall.log.

.PARAMETER AppServer
    Name of the application server (client mode).

.PARAMETER Port
    Application port. Default 8443.

.PARAMETER ServerSide
    Run the server-side checks instead.

.PARAMETER LogLines
    Number of DROP lines to show from the firewall log in server mode.

.EXAMPLE
    .\Test-LabFirewall.ps1 -AppServer srv-app01.corp.example.com -Port 8443

.EXAMPLE
    .\Test-LabFirewall.ps1 -ServerSide

.NOTES
    Makes no changes.
#>
[CmdletBinding(SupportsShouldProcess, DefaultParameterSetName = 'Client')]
param(
    [Parameter(Mandatory, ParameterSetName = 'Client')]
    [ValidateNotNullOrEmpty()]
    [string]$AppServer,

    [ValidateRange(1, 65535)]
    [int]$Port = 8443,

    [Parameter(Mandatory, ParameterSetName = 'Server')]
    [switch]$ServerSide,

    [Parameter(ParameterSetName = 'Server')]
    [ValidateRange(1, 500)]
    [int]$LogLines = 20
)

Get-NetConnectionProfile | Format-Table InterfaceAlias, Name, NetworkCategory -AutoSize

if ($PSCmdlet.ParameterSetName -eq 'Client') {
    Get-NetIPsecRule -PolicyStore ActiveStore | Format-Table DisplayName, InboundSecurity, OutboundSecurity, PolicyStoreSource -AutoSize
    $tcp = Test-NetConnection -ComputerName $AppServer -Port $Port -WarningAction SilentlyContinue
    [pscustomobject]@{ Check = "TCP $Port to $AppServer"; Result = $(if ($tcp.TcpTestSucceeded) { 'Open' } else { 'Blocked' }) }
    Get-NetIPsecQuickModeSA -ErrorAction SilentlyContinue |
        Where-Object RemoteEndpoint -eq $tcp.RemoteAddress.IPAddressToString |
        Format-List LocalEndpoint, RemoteEndpoint, RemotePort, CipherAlgorithm, HashAlgorithm
}
else {
    Get-NetFirewallProfile -PolicyStore ActiveStore -Name Domain |
        Format-List Name, Enabled, DefaultInboundAction, AllowLocalFirewallRules, LogBlocked, LogFileName
    $rule = Get-NetFirewallRule -PolicyStore ActiveStore -DisplayName "APP $Port secure only" -ErrorAction SilentlyContinue
    if ($rule) {
        $rule | Format-List DisplayName, Enabled, Profile, Action, PolicyStoreSourceType
        $rule | Get-NetFirewallSecurityFilter | Format-List Authentication, Encryption, RemoteMachine
    }
    else {
        Write-Warning "Rule 'APP $Port secure only' is not in the active store - check GPO application (gpresult /r)."
    }
    $log = [Environment]::ExpandEnvironmentVariables('%systemroot%\system32\LogFiles\Firewall\pfirewall.log')
    if (Test-Path -Path $log) {
        Get-Content -Path $log | Select-String -Pattern ' DROP ' | Select-Object -Last $LogLines | ForEach-Object Line
    }
    else {
        Write-Warning "No firewall log at $log"
    }
}
