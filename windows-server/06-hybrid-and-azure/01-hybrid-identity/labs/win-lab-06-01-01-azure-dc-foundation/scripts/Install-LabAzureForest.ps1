<#
.SYNOPSIS
    Runs inside AZ-DC1: prepares the caching-None data disk as F: and promotes the practice forest onto it.

.DESCRIPTION
    Implements Tasks 3 and 4 of lab win-lab-06-01-01-azure-dc-foundation.
      1. Refuses to continue if the network adapter has a static IP typed inside Windows (Azure DHCP must stay on).
      2. Initializes the RAW data disk (LUN 0) as GPT, NTFS, drive letter F:, label ADDS.
      3. Installs AD DS and creates forest corp.example.com with NTDS, logs and SYSVOL on F:.
    After the reboot, run it again with -PostPromotion to set the Azure-provided resolver 168.63.129.16 as
    the only DNS forwarder and print the checks of section 9.

.PARAMETER DomainName
    Forest root DNS name. Default corp.example.com.

.PARAMETER NetbiosName
    NetBIOS name. Default CORP.

.PARAMETER PostPromotion
    Run the post-promotion configuration and checks instead of the promotion.

.EXAMPLE
    .\Install-LabAzureForest.ps1 -WhatIf

.NOTES
    Lab: win-lab-06-01-01-azure-dc-foundation. Validation status: static review - not executed.
    The DSRM password is read with Read-Host -AsSecureString; nothing secret is stored.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateNotNullOrEmpty()]
    [string]$DomainName = 'corp.example.com',

    [ValidateNotNullOrEmpty()]
    [string]$NetbiosName = 'CORP',

    [switch]$PostPromotion
)

$ErrorActionPreference = 'Stop'

if ($PostPromotion) {
    if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Set DNS forwarder 168.63.129.16 (Azure-provided DNS)')) {
        Set-DnsServerForwarder -IPAddress 168.63.129.16 -UseRootHint $true
    }
    [pscustomobject]@{
        DhcpEnabled  = (Get-NetIPInterface -AddressFamily IPv4 | Where-Object InterfaceAlias -Like 'Ethernet*' | Select-Object -First 1).Dhcp
        DsaDatabase  = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\NTDS\Parameters').'DSA Database file'
        SysvolPath   = (Get-SmbShare -Name SYSVOL).Path
        Forwarders   = (Get-DnsServerForwarder).IPAddress.IPAddressToString -join ','
        TimeSource   = (& w32tm.exe /query /source | Out-String).Trim()
    }
    return
}

$adapter = Get-NetIPInterface -AddressFamily IPv4 | Where-Object { $_.InterfaceAlias -like 'Ethernet*' -and $_.ConnectionState -eq 'Connected' } |
    Select-Object -First 1
if ($adapter.Dhcp -ne 'Enabled') {
    throw "Adapter $($adapter.InterfaceAlias) has a static IP inside Windows. In Azure keep Windows on DHCP and set Static on the NIC."
}

$raw = Get-Disk | Where-Object PartitionStyle -EQ 'RAW'
if ($raw -and $PSCmdlet.ShouldProcess("Disk $($raw.Number)", 'Initialize GPT, create F: NTFS label ADDS')) {
    $null = $raw | Initialize-Disk -PartitionStyle GPT -PassThru |
        New-Partition -DriveLetter F -UseMaximumSize |
        Format-Volume -FileSystem NTFS -NewFileSystemLabel ADDS -Confirm:$false
}
if (-not (Test-Path F:\) -and -not $WhatIfPreference) { throw 'Volume F: not found - check that the data disk is attached at LUN 0.' }

if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Install-WindowsFeature AD-Domain-Services')) {
    $null = Install-WindowsFeature -Name AD-Domain-Services -IncludeManagementTools
}

if ($PSCmdlet.ShouldProcess($DomainName, 'Install-ADDSForest with NTDS/SYSVOL on F: and restart')) {
    $dsrm = Read-Host -Prompt 'DSRM (Directory Services Restore Mode) password' -AsSecureString
    Install-ADDSForest -DomainName $DomainName -DomainNetbiosName $NetbiosName -InstallDns `
        -DatabasePath 'F:\NTDS' -LogPath 'F:\NTDS' -SysvolPath 'F:\SYSVOL' `
        -SafeModeAdministratorPassword $dsrm -Force
}
