<#
.SYNOPSIS
    Corrects TS-WIN-006: restores secure dynamic updates and re-registers DC locator records.

.DESCRIPTION
    1. Sets DynamicUpdate to Secure on the AD-integrated zones.
    2. Restores default aging (7 days no-refresh, 7 days refresh) and a 7-day
       scavenging interval on this server.
    3. Re-registers this DC's records (nltest /dsregdns, Netlogon restart,
       ipconfig /registerdns). Run step 3 on every DC (use -ComputerName list).
    4. Runs dcdiag DNS registration tests.

.PARAMETER Zone
    AD-integrated zones to repair.

.PARAMETER DomainController
    DCs whose records must be re-registered.

.EXAMPLE
    .\Repair-DcLocatorRecords.ps1 -DomainController DC01, DC02 -WhatIf

.NOTES
    Requires DnsServer module and Domain Admin rights; uses PowerShell remoting for
    other DCs. Static review; not executed on a lab host.
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [string[]]$Zone = @('corp.example.com', '_msdcs.corp.example.com'),
    [string[]]$DomainController = @('DC01', 'DC02')
)

$sevenDays = New-TimeSpan -Days 7
foreach ($z in $Zone) {
    if ($PSCmdlet.ShouldProcess($z, 'DynamicUpdate Secure, aging 7 d / 7 d')) {
        Set-DnsServerPrimaryZone -Name $z -DynamicUpdate Secure
        Set-DnsServerZoneAging -Name $z -Aging $true -NoRefreshInterval $sevenDays -RefreshInterval $sevenDays
    }
}

if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Scavenging interval 7 days')) {
    Set-DnsServerScavenging -ScavengingState $true -ScavengingInterval $sevenDays
}

foreach ($dc in $DomainController) {
    if ($PSCmdlet.ShouldProcess($dc, 'Re-register DC locator and host records')) {
        Invoke-Command -ComputerName $dc -ScriptBlock {
            & nltest.exe /dsregdns | Out-Null
            Restart-Service -Name Netlogon
            & ipconfig.exe /registerdns | Out-Null
        }
    }
}

Start-Sleep -Seconds 30
Resolve-DnsName -Name '_ldap._tcp.dc._msdcs.corp.example.com' -Type SRV |
    Where-Object Type -eq 'SRV' | Select-Object NameTarget, Port, Priority, Weight
& dcdiag.exe /test:RegisterInDNS /DnsDomain:corp.example.com
