<#
.SYNOPSIS
    Promotes DC02 as an additional domain controller, DNS server and global
    catalog in corp.example.com (project 07-cisco-microsoft-integrated-infrastructure).

.DESCRIPTION
    Sets the static address 10.0.100.12/24 (DNS: DC01 first, itself second),
    installs AD DS + DNS, then promotes the server with Install-ADDSDomainController.
    Domain credentials come from Get-Credential and the DSRM password from
    Read-Host -AsSecureString; nothing is stored. After the reboot, run with
    -Phase PostConfig to set DNS client order (partner first, self second, which
    avoids the "island" problem) and to configure NT5DS time sync.

    Static review only - not executed on an emulator.

.PARAMETER Phase
    Promote or PostConfig.

.EXAMPLE
    .\Install-AdditionalDC.ps1 -Phase Promote -WhatIf

.EXAMPLE
    .\Install-AdditionalDC.ps1 -Phase PostConfig -Verbose
#>
#Requires -Version 5.1
#Requires -RunAsAdministrator
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('Promote', 'PostConfig')]
    [string]$Phase,

    [ValidateNotNullOrEmpty()][string]$InterfaceAlias = 'Ethernet',
    [ValidatePattern('^[A-Za-z0-9-]{1,15}$')][string]$NewComputerName = 'DC02',
    [ValidatePattern('^\d{1,3}(\.\d{1,3}){3}$')][string]$IPAddress = '10.0.100.12',
    [ValidateRange(8, 30)][int]$PrefixLength = 24,
    [ValidatePattern('^\d{1,3}(\.\d{1,3}){3}$')][string]$DefaultGateway = '10.0.100.1',
    [ValidatePattern('^\d{1,3}(\.\d{1,3}){3}$')][string]$PartnerDns = '10.0.100.11',
    [ValidateNotNullOrEmpty()][string]$DomainName = 'corp.example.com',
    [ValidateNotNullOrEmpty()][string]$SiteName = 'Default-First-Site-Name'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$nic = Get-NetAdapter -Name $InterfaceAlias

if ($Phase -eq 'Promote') {
    $present = Get-NetIPAddress -InterfaceIndex $nic.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue |
        Where-Object { $_.IPAddress -eq $IPAddress }
    if (-not $present -and $PSCmdlet.ShouldProcess($InterfaceAlias, "Set $IPAddress/$PrefixLength")) {
        Set-NetIPInterface -InterfaceIndex $nic.ifIndex -Dhcp Disabled
        Get-NetIPAddress -InterfaceIndex $nic.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue |
            Remove-NetIPAddress -Confirm:$false
        New-NetIPAddress -InterfaceIndex $nic.ifIndex -IPAddress $IPAddress -PrefixLength $PrefixLength -DefaultGateway $DefaultGateway | Out-Null
    }
    if ($PSCmdlet.ShouldProcess($InterfaceAlias, "DNS client -> $PartnerDns")) {
        Set-DnsClientServerAddress -InterfaceIndex $nic.ifIndex -ServerAddresses $PartnerDns
    }
    if ($env:COMPUTERNAME -ne $NewComputerName -and $PSCmdlet.ShouldProcess($env:COMPUTERNAME, "Rename to $NewComputerName")) {
        Rename-Computer -NewName $NewComputerName -Force
        Write-Warning "Renamed to $NewComputerName. Reboot, then run -Phase Promote again."
        return
    }
    if ($PSCmdlet.ShouldProcess('AD-Domain-Services, DNS', 'Install Windows features')) {
        Install-WindowsFeature -Name AD-Domain-Services, DNS -IncludeManagementTools | Out-Null
    }

    $credential = Get-Credential -Message "Account in CORP\Domain Admins to promote $NewComputerName"
    $dsrm = Read-Host -Prompt 'Directory Services Restore Mode password' -AsSecureString
    if ($PSCmdlet.ShouldProcess($DomainName, 'Promote additional domain controller (GC + DNS)')) {
        Import-Module ADDSDeployment
        Install-ADDSDomainController -DomainName $DomainName -Credential $credential -SiteName $SiteName `
            -InstallDns -NoGlobalCatalog:$false -SafeModeAdministratorPassword $dsrm `
            -DatabasePath 'C:\Windows\NTDS' -LogPath 'C:\Windows\NTDS' -SysvolPath 'C:\Windows\SYSVOL' -Force
    }
    return
}

# PostConfig: partner first, self second; domain hierarchy time
if ($PSCmdlet.ShouldProcess($InterfaceAlias, "DNS client -> $PartnerDns, 127.0.0.1")) {
    Set-DnsClientServerAddress -InterfaceIndex $nic.ifIndex -ServerAddresses @($PartnerDns, '127.0.0.1')
}
if ($PSCmdlet.ShouldProcess('W32Time', 'Use domain hierarchy (NT5DS)')) {
    & w32tm.exe /config /syncfromflags:domhier /update | Out-Null
    Restart-Service -Name W32Time
}
Write-Output 'Verify: repadmin /replsummary ; dcdiag /test:dns /q ; w32tm /query /source'
