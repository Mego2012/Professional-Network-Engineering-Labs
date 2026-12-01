<#
.SYNOPSIS
    Creates a forest trust between the local forest and a partner forest, with selective authentication.

.DESCRIPTION
    Implements Task 3 of lab win-lab-02-05-forest-trust-dns. Run on DC01 (corp.example.com)
    as an Enterprise Admin. There is no ActiveDirectory-module cmdlet that creates trusts,
    so the script uses System.DirectoryServices.ActiveDirectory:
      1. Prompts for partner Enterprise Admin credentials (Get-Credential). The password
         is handed to DirectoryContext in memory only; it is never written anywhere.
      2. Forest.CreateTrustRelationship() creates both sides (two-way by default).
      3. Forest.SetSelectiveAuthenticationStatus() enables selective authentication on
         the local (outbound) side, so partner users authenticate only to computers
         where they have 'Allowed to Authenticate'.
      4. Forest.VerifyTrustRelationship() validates the trust.
    SID filtering remains at its secure default (enabled) for forest trusts.

.PARAMETER PartnerForest
    Partner forest root DNS name.

.PARAMETER Direction
    Bidirectional, Outbound (local trusts partner) or Inbound.

.PARAMETER SelectiveAuthentication
    Enable selective authentication for the outbound side (default $true).

.EXAMPLE
    .\New-LabForestTrust.ps1 -WhatIf

.EXAMPLE
    .\New-LabForestTrust.ps1 -PartnerForest lab.example.net -Direction Bidirectional

.NOTES
    Lab: win-lab-02-05-forest-trust-dns. Validation status: static review.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [ValidatePattern('^([a-z0-9-]+\.)+[a-z]{2,}$')]
    [string]$PartnerForest = 'lab.example.net',

    [ValidateSet('Bidirectional', 'Outbound', 'Inbound')]
    [string]$Direction = 'Bidirectional',

    [bool]$SelectiveAuthentication = $true
)

#Requires -Modules ActiveDirectory
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.DirectoryServices

try {
    Resolve-DnsName -Name "_ldap._tcp.dc._msdcs.$PartnerForest" -Type SRV -ErrorAction Stop | Out-Null
}
catch {
    throw "Cannot resolve DCs of $PartnerForest. Create the conditional forwarder first (Add-LabConditionalForwarder.ps1)."
}

$local = [System.DirectoryServices.ActiveDirectory.Forest]::GetCurrentForest()
$existing = Get-ADTrust -Filter "Target -eq '$PartnerForest'" -ErrorAction SilentlyContinue

if (-not $existing) {
    if ($PSCmdlet.ShouldProcess("$($local.Name) <-> $PartnerForest", "Create $Direction forest trust")) {
        $cred = Get-Credential -Message "Enterprise Admin of $PartnerForest" -UserName "$(($PartnerForest -split '\.')[0].ToUpperInvariant())\Administrator"
        $ctx = New-Object System.DirectoryServices.ActiveDirectory.DirectoryContext('Forest', $PartnerForest,
            $cred.UserName, $cred.GetNetworkCredential().Password)
        $remote = [System.DirectoryServices.ActiveDirectory.Forest]::GetForest($ctx)
        $dir = [System.DirectoryServices.ActiveDirectory.TrustDirection]::$Direction
        $local.CreateTrustRelationship($remote, $dir)
    }
}
else {
    Write-Verbose "Trust to $PartnerForest already exists (Direction $($existing.Direction))."
}

if ($Direction -ne 'Inbound' -and $PSCmdlet.ShouldProcess($PartnerForest, "Selective authentication = $SelectiveAuthentication")) {
    $local.SetSelectiveAuthenticationStatus($PartnerForest, $SelectiveAuthentication)
}

if ($PSCmdlet.ShouldProcess($PartnerForest, 'Verify trust')) {
    $local.VerifyTrustRelationship($PartnerForest, [System.DirectoryServices.ActiveDirectory.TrustDirection]::$Direction)
    Write-Output "Trust with $PartnerForest verified."
}

Get-ADTrust -Filter "Target -eq '$PartnerForest'" -ErrorAction SilentlyContinue |
    Select-Object Name, Direction, ForestTransitive, SelectiveAuthentication, SIDFilteringForestAware, SIDFilteringQuarantined
