#Requires -Version 5.1
#Requires -RunAsAdministrator
#Requires -Modules DhcpServer
<#
.SYNOPSIS
    Failover recovery runbook for lab 03-02-03: export, PARTNER-DOWN, remove and re-create a relationship.

.DESCRIPTION
    Run on the surviving partner.
      -Action Export              Export-DhcpServer (configuration + leases) to -BackupPath.
      -Action PartnerDown         Set-DhcpServerv4Failover -PartnerDown (survivor may use the partner's pool after MCLT).
      -Action RemoveRelationship  Remove-DhcpServerv4Failover; the survivor keeps the scope and all leases.
      -Action CreateRelationship  Re-create the load-balance relationship with a rebuilt -PartnerServer.
                                  The shared secret is read with Read-Host -AsSecureString.

.PARAMETER Action
    Export, PartnerDown, RemoveRelationship or CreateRelationship.

.PARAMETER Relationship
    Relationship name (default DHCP01-DHCP02).

.PARAMETER PartnerServer
    FQDN of the (rebuilt) partner, required for CreateRelationship.

.PARAMETER ScopeId
    Scope protected by the relationship (default 10.0.10.0).

.PARAMETER BackupPath
    Export file (default C:\DhcpBackup\dhcp-export.xml).

.EXAMPLE
    .\Restore-DhcpFailoverPartner.ps1 -Action PartnerDown -WhatIf

.EXAMPLE
    .\Restore-DhcpFailoverPartner.ps1 -Action CreateRelationship -PartnerServer srv-dhcp01.corp.example.com

.NOTES
    Lab: win-lab-03-02-03-dhcp-failover-recovery-rogue. Static review only - not executed on an emulator.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory)]
    [ValidateSet('Export', 'PartnerDown', 'RemoveRelationship', 'CreateRelationship')]
    [string]$Action,

    [string]$Relationship = 'DHCP01-DHCP02',

    [ValidatePattern('^[a-z0-9.-]+$')]
    [string]$PartnerServer,

    [ipaddress]$ScopeId = '10.0.10.0',

    [string]$BackupPath = 'C:\DhcpBackup\dhcp-export.xml'
)

$ErrorActionPreference = 'Stop'

switch ($Action) {
    'Export' {
        if ($PSCmdlet.ShouldProcess($BackupPath, 'Export DHCP configuration and leases')) {
            $dir = Split-Path -Path $BackupPath -Parent
            New-Item -Path $dir -ItemType Directory -Force | Out-Null
            Export-DhcpServer -File $BackupPath -Leases -Force
            Get-Item -Path $BackupPath | Select-Object FullName, Length, LastWriteTime
        }
    }
    'PartnerDown' {
        $f = Get-DhcpServerv4Failover -Name $Relationship
        Write-Verbose "Current state: $($f.State); MCLT $($f.MaxClientLeadTime)"
        if ($f.State -ne 'CommunicationInterrupted') {
            Write-Warning "State is $($f.State). Declare PARTNER-DOWN only when the partner is really unavailable."
        }
        if ($PSCmdlet.ShouldProcess($Relationship, 'Transition to PARTNER-DOWN')) {
            Set-DhcpServerv4Failover -Name $Relationship -PartnerDown -Force
            Write-Output "Partner's free addresses become usable after MCLT ($($f.MaxClientLeadTime))."
        }
    }
    'RemoveRelationship' {
        if ($PSCmdlet.ShouldProcess($Relationship, 'Remove failover relationship (survivor keeps scope and leases)')) {
            Remove-DhcpServerv4Failover -Name $Relationship -Force
        }
    }
    'CreateRelationship' {
        if (-not $PartnerServer) { throw '-PartnerServer is required for CreateRelationship.' }
        if (-not (Get-DhcpServerInDC | Where-Object DnsName -eq $PartnerServer)) {
            throw "$PartnerServer is not authorized in AD. Run Add-DhcpServerInDC for it first."
        }
        if ($PSCmdlet.ShouldProcess($Relationship, "Create load-balance failover with $PartnerServer for $ScopeId")) {
            $secure = Read-Host -AsSecureString -Prompt 'Failover shared secret'
            $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
            try {
                Add-DhcpServerv4Failover -Name $Relationship -PartnerServer $PartnerServer -ScopeId $ScopeId `
                    -LoadBalancePercent 50 -MaxClientLeadTime ([timespan]'01:00:00') -AutoStateTransition $true `
                    -StateSwitchInterval ([timespan]'01:00:00') `
                    -SharedSecret ([Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr))
            }
            finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr) }
        }
    }
}

Get-DhcpServerv4Failover -ErrorAction SilentlyContinue | Format-List Name, PartnerServer, Mode, State, ScopeId
