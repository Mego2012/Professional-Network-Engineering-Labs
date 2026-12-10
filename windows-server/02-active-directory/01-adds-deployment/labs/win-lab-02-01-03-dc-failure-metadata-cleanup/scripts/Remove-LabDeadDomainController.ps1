<#
.SYNOPSIS
    Removes a permanently failed domain controller: optional FSMO seizure, metadata cleanup and DNS cleanup.

.DESCRIPTION
    Implements Tasks 2-4 of lab win-lab-02-01-03-dc-failure-metadata-cleanup. Run on the surviving DC (DC01)
    as a Domain Admin (Enterprise Admin if the dead DC held forest-wide roles). Steps, each behind ShouldProcess:
      0. Safety: refuses to continue if the dead DC still answers on LDAP (TCP 389) - never clean up a DC that
         may come back.
      1. -SeizeRoles: Move-ADDirectoryServerOperationMasterRole -Force for every role the dead DC holds.
      2. Metadata cleanup with ntdsutil "metadata cleanup" "remove selected server <server object DN>".
      3. DNS: removes A, NS, SRV and CNAME records in corp.example.com and _msdcs.corp.example.com that point to
         the dead DC's name, IP or DSA GUID.
      4. Removes the dead DC's computer and server objects if they survived step 2.

.PARAMETER DeadDC
    Short name of the failed DC (default DC02).

.PARAMETER DeadIP
    Its IPv4 address (default 10.0.100.11).

.PARAMETER SeizeRoles
    Seize the FSMO roles the dead DC holds to this DC.

.EXAMPLE
    .\Remove-LabDeadDomainController.ps1 -SeizeRoles -WhatIf

.NOTES
    Lab: win-lab-02-01-03-dc-failure-metadata-cleanup. Validation status: static review - not executed.
    A DC whose roles were seized must never be reconnected to the network.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [ValidatePattern('^[A-Za-z0-9-]{1,15}$')]
    [string]$DeadDC = 'DC02',

    [ipaddress]$DeadIP = '10.0.100.11',

    [switch]$SeizeRoles
)

$ErrorActionPreference = 'Stop'
Import-Module ActiveDirectory
$domain = Get-ADDomain
$forest = Get-ADForest
$zone = $domain.DNSRoot
$msdcs = "_msdcs.$($forest.RootDomain)"

if ((Test-NetConnection -ComputerName $DeadIP -Port 389 -WarningAction SilentlyContinue).TcpTestSucceeded) {
    throw "$DeadDC ($DeadIP) still answers on LDAP. Do not clean up a DC that is alive - demote it instead."
}

$fqdn = "$DeadDC.$zone".ToLowerInvariant()
$serverObj = Get-ADObject -SearchBase "CN=Sites,$((Get-ADRootDSE).configurationNamingContext)" `
    -Filter "objectClass -eq 'server' -and Name -eq '$DeadDC'" -Properties dNSHostName
$ntds = if ($serverObj) { Get-ADObject -SearchBase $serverObj.DistinguishedName -Filter "objectClass -eq 'nTDSDSA'" -Properties objectGUID }
$dsaGuid = if ($ntds) { $ntds.objectGUID.Guid } else { $null }

# 1. FSMO seizure
$roles = @()
if ($domain.PDCEmulator -like "$DeadDC.*") { $roles += 'PDCEmulator' }
if ($domain.RIDMaster -like "$DeadDC.*") { $roles += 'RIDMaster' }
if ($domain.InfrastructureMaster -like "$DeadDC.*") { $roles += 'InfrastructureMaster' }
if ($forest.SchemaMaster -like "$DeadDC.*") { $roles += 'SchemaMaster' }
if ($forest.DomainNamingMaster -like "$DeadDC.*") { $roles += 'DomainNamingMaster' }
if ($roles -and $SeizeRoles -and $PSCmdlet.ShouldProcess($env:COMPUTERNAME, "SEIZE $($roles -join ', ') from $DeadDC")) {
    Move-ADDirectoryServerOperationMasterRole -Identity $env:COMPUTERNAME -OperationMasterRole $roles -Force -Confirm:$false
}
elseif ($roles -and -not $SeizeRoles) {
    Write-Warning "$DeadDC still holds: $($roles -join ', '). Re-run with -SeizeRoles."
}

# 2. Metadata cleanup
if ($serverObj -and $ntds -and $PSCmdlet.ShouldProcess($serverObj.DistinguishedName, 'ntdsutil metadata cleanup (remove selected server)')) {
    & ntdsutil.exe 'metadata cleanup' "remove selected server $($serverObj.DistinguishedName)" quit quit
    if ($LASTEXITCODE -ne 0) { Write-Warning "ntdsutil exit code $LASTEXITCODE - check its output and run the interactive sequence from the README." }
}

# 3. DNS cleanup (both zones)
foreach ($z in $zone, $msdcs) {
    $records = Get-DnsServerResourceRecord -ZoneName $z -ErrorAction SilentlyContinue | Where-Object {
        $d = $_.RecordData
        ($_.RecordType -eq 'A' -and $d.IPv4Address.IPAddressToString -eq $DeadIP.IPAddressToString) -or
        ($_.RecordType -eq 'NS' -and $d.NameServer -like "$fqdn*") -or
        ($_.RecordType -eq 'SRV' -and $d.DomainName -like "$fqdn*") -or
        ($_.RecordType -eq 'CNAME' -and $dsaGuid -and $_.HostName -eq $dsaGuid)
    }
    foreach ($r in $records) {
        if ($PSCmdlet.ShouldProcess("$($r.HostName).$z [$($r.RecordType)]", 'Remove DNS record')) {
            $r | Remove-DnsServerResourceRecord -ZoneName $z -Force
        }
    }
}

# 4. Leftover objects
$comp = Get-ADComputer -Filter "Name -eq '$DeadDC'" -ErrorAction SilentlyContinue
if ($comp -and $PSCmdlet.ShouldProcess($comp.DistinguishedName, 'Remove leftover computer object')) {
    Set-ADObject -Identity $comp.DistinguishedName -ProtectedFromAccidentalDeletion $false
    Remove-ADObject -Identity $comp.DistinguishedName -Recursive -Confirm:$false
}
$left = Get-ADObject -SearchBase "CN=Sites,$((Get-ADRootDSE).configurationNamingContext)" -Filter "objectClass -eq 'server' -and Name -eq '$DeadDC'"
if ($left -and $PSCmdlet.ShouldProcess($left.DistinguishedName, 'Remove leftover server object')) {
    Remove-ADObject -Identity $left.DistinguishedName -Recursive -Confirm:$false
}

Get-ADDomainController -Filter * | Select-Object Name, IPv4Address, OperationMasterRoles
