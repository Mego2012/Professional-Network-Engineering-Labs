#Requires -Version 5.1
<#
.SYNOPSIS
    Injects the four faults of lab 03-01-04 from CL01 (run as a domain admin with RSAT DNS). Do not read before
    solving the lab.

.EXAMPLE
    .\Invoke-DnssecFaults.ps1 -WhatIf

.NOTES
    Lab: win-lab-03-01-04-dnssec-signing-validation-nrpt. Lab-owned servers only. Static review only.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$Zone = 'corp.example.com',
    [string]$Signer = 'DC01',
    [string]$Resolver = 'SRV-DNS01'
)

$ErrorActionPreference = 'Stop'
$rc = Get-Credential -Message "Local administrator of $Resolver (workgroup)"

if ($PSCmdlet.ShouldProcess($Resolver, 'Fault 1')) {
    Invoke-Command -ComputerName $Resolver -Credential $rc -ScriptBlock {
        param($z)
        Get-DnsServerTrustAnchor -Name $z | Remove-DnsServerTrustAnchor -Force
        $bogus = [Convert]::ToBase64String((1..260 | ForEach-Object { Get-Random -Maximum 256 }) -as [byte[]])
        Add-DnsServerTrustAnchor -Name $z -CryptoAlgorithm RsaSha256 -KeyProtocol DnsSec -Base64Data $bogus
        Clear-DnsServerCache -Force
    } -ArgumentList $Zone
}
if ($PSCmdlet.ShouldProcess($Resolver, 'Fault 2')) {
    Invoke-Command -ComputerName $Resolver -Credential $rc -ScriptBlock {
        Set-DnsServerSetting -InputObject ((Get-DnsServerSetting -All) | ForEach-Object { $_.EnableDnsSec = $false; $_ })
        Restart-Service DNS
    }
}
if ($PSCmdlet.ShouldProcess('CL01 NRPT', 'Fault 3')) {
    Get-DnsClientNrptRule | Where-Object Namespace -contains ".$Zone" | Remove-DnsClientNrptRule -Force
    Add-DnsClientNrptRule -Namespace '.corp.example.net' -DnsSecEnable -DnsSecValidationRequired -Comment 'Lab 03-01-04'
}
if ($PSCmdlet.ShouldProcess("$Signer $Zone", 'Fault 4')) {
    Invoke-DnsServerZoneUnsign -ComputerName $Signer -ZoneName $Zone -Force
}
Write-Output 'Faults injected. Wait for AD replication (or force it) before testing.'
