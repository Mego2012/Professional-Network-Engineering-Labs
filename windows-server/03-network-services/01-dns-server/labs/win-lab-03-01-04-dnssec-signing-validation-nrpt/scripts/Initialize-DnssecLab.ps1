#Requires -Version 5.1
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Baseline for lab 03-01-04. -Role Signer (DC01): signs corp.example.com with explicit KSK/ZSK, NSEC3 and RFC 5011
    rollover, distributes trust anchors to AD DNS servers. -Role Resolver (SRV-DNS01): DNS role, conditional forwarder
    to DC01, trust anchor imported from DC01's DNSKEY (KSK), DNSSEC validation on. -Role Client (CL01): NRPT rule
    that requires validation for .corp.example.com.

.EXAMPLE
    .\Initialize-DnssecLab.ps1 -Role Signer -WhatIf

.NOTES
    Lab: win-lab-03-01-04-dnssec-signing-validation-nrpt. Static review only - not executed by the authors.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][ValidateSet('Signer', 'Resolver', 'Client')][string]$Role,
    [string]$Zone = 'corp.example.com',
    [string]$SignerIp = '10.0.100.10'
)

$ErrorActionPreference = 'Stop'

switch ($Role) {
    'Signer' {
        if ($PSCmdlet.ShouldProcess($Zone, 'Configure keys, NSEC3, trust anchor distribution and sign')) {
            if (-not (Get-DnsServerSigningKey -ZoneName $Zone -ErrorAction SilentlyContinue)) {
                Add-DnsServerSigningKey -ZoneName $Zone -Type KeySigningKey -CryptoAlgorithm RsaSha256 -KeyLength 2048
                Add-DnsServerSigningKey -ZoneName $Zone -Type ZoneSigningKey -CryptoAlgorithm RsaSha256 -KeyLength 1024
            }
            Set-DnsServerDnsSecZoneSetting -ZoneName $Zone -DenialOfExistence NSec3 -NSec3Iterations 0 -NSec3RandomSaltLength 0 `
                -DistributeTrustAnchor DnsKey -EnableRfc5011KeyRollover $true
            Invoke-DnsServerZoneSign -ZoneName $Zone -Force
        }
        Get-DnsServerSigningKey -ZoneName $Zone | Format-Table KeyType, CryptoAlgorithm, KeyLength, KeyId
        Get-DnsServerTrustAnchor -Name $Zone | Format-Table TrustAnchorName, TrustAnchorType, TrustAnchorState
    }
    'Resolver' {
        if ((Get-WindowsFeature DNS).InstallState -ne 'Installed' -and $PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Install DNS')) {
            Install-WindowsFeature DNS -IncludeManagementTools | Out-Null
        }
        if ($PSCmdlet.ShouldProcess($Zone, "Conditional forwarder to $SignerIp and trust anchor")) {
            if (-not (Get-DnsServerZone -Name $Zone -ErrorAction SilentlyContinue)) {
                Add-DnsServerConditionalForwarderZone -Name $Zone -MasterServers $SignerIp
            }
            $ksk = Resolve-DnsName -Name $Zone -Type DNSKEY -Server $SignerIp -DnsOnly | Where-Object { $_.Flags -eq 257 } | Select-Object -First 1
            if (-not $ksk) { throw "No KSK (flags 257) returned by $SignerIp for $Zone - is the zone signed?" }
            Get-DnsServerTrustAnchor -Name $Zone -ErrorAction SilentlyContinue | Remove-DnsServerTrustAnchor -Force -ErrorAction SilentlyContinue
            Add-DnsServerTrustAnchor -Name $Zone -CryptoAlgorithm RsaSha256 -KeyProtocol DnsSec -Base64Data ([Convert]::ToBase64String($ksk.Key))
            Set-DnsServerSetting -InputObject ((Get-DnsServerSetting -All) | ForEach-Object { $_.EnableDnsSec = $true; $_ })
        }
        Get-DnsServerTrustAnchor -Name $Zone | Format-Table TrustAnchorName, TrustAnchorType, TrustAnchorState
    }
    'Client' {
        if ($PSCmdlet.ShouldProcess(".$Zone", 'NRPT rule requiring DNSSEC validation')) {
            Get-DnsClientNrptRule | Where-Object Namespace -contains ".$Zone" | Remove-DnsClientNrptRule -Force
            Add-DnsClientNrptRule -Namespace ".$Zone" -DnsSecEnable -DnsSecValidationRequired -Comment 'Lab 03-01-04'
            Clear-DnsClientCache
        }
        Get-DnsClientNrptPolicy | Format-Table Namespace, DnsSecValidationRequired, NameServers
    }
}
