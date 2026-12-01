<#
.SYNOPSIS
    Places the FSMO roles and applies the DNS design of project
    08-active-directory-enterprise-deployment.

.DESCRIPTION
    FSMO placement (all DCs are global catalogs, so the Infrastructure Master
    can sit anywhere):
        DC01  Schema Master, Domain Naming Master, PDC Emulator
        DC02  RID Master, Infrastructure Master
    The PDC emulator is the forest time root and is configured as a reliable
    time source (-PdcNtpSource).

    DNS design:
        - corp.example.com and _msdcs.corp.example.com AD-integrated, secure updates only.
        - Reverse zones per site aggregate (10.0/16, 10.1/16, 10.2/16 -> 0/1/2.10.in-addr.arpa).
        - Forwarders on every writable DC; scavenging enabled on DC01 only.
        - DNS client order on each DC: partner/hub first, itself second.
    Run on DC01 with Domain Admins + Enterprise Admins rights.

    Static review only - not executed on an emulator.

.EXAMPLE
    .\Set-FsmoAndDnsDesign.ps1 -WhatIf

.EXAMPLE
    .\Set-FsmoAndDnsDesign.ps1 -Forwarder 192.0.2.53 -Verbose
#>
#Requires -Version 5.1
#Requires -Modules ActiveDirectory, DnsServer
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param(
    [ValidateNotNullOrEmpty()][string]$Dc01 = 'DC01',
    [ValidateNotNullOrEmpty()][string]$Dc02 = 'DC02',
    [ValidateNotNullOrEmpty()][string]$DomainName = 'corp.example.com',
    [string[]]$Forwarder = @('192.0.2.53'),
    [ValidateNotNullOrEmpty()][string]$PdcNtpSource = '0.pool.ntp.org,0x8 1.pool.ntp.org,0x8',
    [string[]]$WritableDc = @('DC01', 'DC02', 'DC03')
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# ---------------- FSMO ----------------
$placement = @{
    $Dc01 = @('SchemaMaster', 'DomainNamingMaster', 'PDCEmulator')
    $Dc02 = @('RIDMaster', 'InfrastructureMaster')
}
foreach ($dc in $placement.Keys) {
    foreach ($role in $placement[$dc]) {
        $current = if ($role -in 'SchemaMaster', 'DomainNamingMaster') { (Get-ADForest).$role } else { (Get-ADDomain).$role }
        if ($current -notlike "$dc.*" -and $PSCmdlet.ShouldProcess($role, "Transfer from $current to $dc")) {
            Move-ADDirectoryServerOperationMasterRole -Identity $dc -OperationMasterRole $role -Confirm:$false
        }
    }
}

# Time root on the PDC emulator (runs locally on the PDC; use Invoke-Command if run elsewhere)
$pdc = (Get-ADDomain).PDCEmulator
if ($PSCmdlet.ShouldProcess($pdc, "Configure reliable NTP source $PdcNtpSource")) {
    Invoke-Command -ComputerName $pdc -ScriptBlock {
        param($peers)
        & w32tm.exe /config /manualpeerlist:$peers /syncfromflags:manual /reliable:yes /update | Out-Null
        Restart-Service -Name W32Time
    } -ArgumentList $PdcNtpSource
}

# ---------------- DNS ----------------
foreach ($zone in $DomainName, "_msdcs.$DomainName") {
    if ($PSCmdlet.ShouldProcess($zone, 'Secure dynamic updates only')) {
        Set-DnsServerPrimaryZone -ComputerName $Dc01 -Name $zone -DynamicUpdate Secure
    }
}

$reverse = @('10.0.0.0/16', '10.1.0.0/16', '10.2.0.0/16', '10.255.0.0/16')
$zones = (Get-DnsServerZone -ComputerName $Dc01).ZoneName
foreach ($net in $reverse) {
    $o = ($net -split '/')[0] -split '\.'
    $zoneName = '{0}.{1}.in-addr.arpa' -f $o[1], $o[0]
    if ($zones -notcontains $zoneName -and $PSCmdlet.ShouldProcess($zoneName, 'Create AD-integrated reverse zone (forest scope)')) {
        Add-DnsServerPrimaryZone -ComputerName $Dc01 -NetworkId $net -ReplicationScope Forest -DynamicUpdate Secure
    }
}

foreach ($dc in $WritableDc) {
    if ($Forwarder.Count -gt 0 -and $PSCmdlet.ShouldProcess($dc, "Forwarders $($Forwarder -join ',')")) {
        Set-DnsServerForwarder -ComputerName $dc -IPAddress $Forwarder -UseRootHint $true
    }
}

# Scavenging on one server only avoids competing scavengers and simplifies troubleshooting
if ($PSCmdlet.ShouldProcess($Dc01, 'Enable scavenging 7+7 days')) {
    Set-DnsServerScavenging -ComputerName $Dc01 -ScavengingState $true -ScavengingInterval 7.00:00:00 `
        -RefreshInterval 7.00:00:00 -NoRefreshInterval 7.00:00:00 -ApplyOnAllZones
}

Write-Output 'Verify: netdom query fsmo ; dcdiag /test:dns /e /q ; Get-DnsServerZone -ComputerName DC01'
