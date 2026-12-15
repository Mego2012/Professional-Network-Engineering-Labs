<#
.SYNOPSIS
    Injects the replication faults of lab win-lab-02-04-03-replication-failure-recovery (instructor script).

.DESCRIPTION
    Run on DC01 as an Enterprise Admin. Faults:
      A  Deletes BR1-DC01's <DSA GUID>._msdcs CNAME on every DNS server and disables its Netlogon DNS
         re-registration until restart (Netlogon stopped on BR1-DC01)
      B  repadmin /options BR1-DC01 +DISABLE_INBOUND_REPL (left behind after "maintenance")
      C  Prepares the lingering-object scenario: lowers tombstoneLifetime to 2 days (minimum), creates OU=LingerTest
         with 5 users, then isolates BR1-DC01 (RTR01 BR1 NIC disabled) and deletes the users on DC01.
         The instructor leaves BR1-DC01 isolated for at least 3 days (or uses saved checkpoints of a prepared run).
    Fault D (checkpoint revert of DC02) is done on the Hyper-V host - see the README. All steps honour -WhatIf.

.PARAMETER Fault
    A, B or C.

.EXAMPLE
    .\Invoke-LabReplicationFault.ps1 -Fault A -WhatIf

.NOTES
    Lab: win-lab-02-04-03-replication-failure-recovery. Validation status: static review - not executed.
    Restore tombstoneLifetime to 180 after the lab (section 14).
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateSet('A', 'B', 'C')]
    [string]$Fault,

    # Branch domain controller and the router that isolates it.
    [ValidateNotNullOrEmpty()]
    [string]$BranchDC = 'br1-dc01.corp.example.com',

    [ValidateNotNullOrEmpty()]
    [string]$BranchRouter = 'rtr01.corp.example.com'
)

$ErrorActionPreference = 'Stop'
Import-Module ActiveDirectory, DnsServer
$forestRoot = (Get-ADForest).RootDomain
$config = (Get-ADRootDSE).configurationNamingContext

switch ($Fault) {
    'A' {
        $ntds = Get-ADObject -Identity (Get-ADDomainController -Identity BR1-DC01).NTDSSettingsObjectDN -Properties objectGUID
        $guid = $ntds.objectGUID.Guid
        if ($PSCmdlet.ShouldProcess("$guid._msdcs.$forestRoot", 'Stop Netlogon on BR1-DC01 and delete CNAME on all DNS servers')) {
            Invoke-Command -ComputerName $BranchDC -ScriptBlock { Stop-Service Netlogon -Force }
            foreach ($dc in 'dc01', 'dc02', 'br1-dc01') {
                Get-DnsServerResourceRecord -ComputerName "$dc.corp.example.com" -ZoneName "_msdcs.$forestRoot" -Name $guid -RRType CName -ErrorAction SilentlyContinue |
                    Remove-DnsServerResourceRecord -ComputerName "$dc.corp.example.com" -ZoneName "_msdcs.$forestRoot" -Force
                Invoke-Command -ComputerName "$dc.corp.example.com" -ScriptBlock { Clear-DnsServerCache -Force }
            }
        }
    }
    'B' {
        if ($PSCmdlet.ShouldProcess('BR1-DC01', 'repadmin /options +DISABLE_INBOUND_REPL')) {
            & repadmin.exe /options BR1-DC01 +DISABLE_INBOUND_REPL
        }
    }
    'C' {
        $dsService = "CN=Directory Service,CN=Windows NT,CN=Services,$config"
        if ($PSCmdlet.ShouldProcess($dsService, 'Set tombstoneLifetime = 2 days (lab only)')) {
            Set-ADObject -Identity $dsService -Replace @{ tombstoneLifetime = 2 }
        }
        $ou = "OU=LingerTest,$((Get-ADDomain).DistinguishedName)"
        if ($PSCmdlet.ShouldProcess($ou, 'Create OU with 5 users and replicate everywhere')) {
            New-ADOrganizationalUnit -Name LingerTest -ProtectedFromAccidentalDeletion $false
            1..5 | ForEach-Object { New-ADUser -Name "linger$_" -Path $ou }
            & repadmin.exe /syncall DC01 /AdeP | Out-Null
        }
        if ($PSCmdlet.ShouldProcess('BR1-DC01', 'Isolate (disable RTR01 BR1 NIC) and delete the users on DC01')) {
            Invoke-Command -ComputerName $BranchRouter -ScriptBlock { Disable-NetAdapter -Name BR1 -Confirm:$false }
            Get-ADUser -SearchBase $ou -Filter * | Remove-ADUser -Confirm:$false
            Write-Warning 'Leave BR1-DC01 isolated for at least 3 days (tombstone lifetime 2 days + garbage collection) before Task 4.'
        }
    }
}
