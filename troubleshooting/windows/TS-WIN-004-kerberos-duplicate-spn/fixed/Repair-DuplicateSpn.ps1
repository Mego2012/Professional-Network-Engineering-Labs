<#
.SYNOPSIS
    Corrects TS-WIN-004: removes duplicate SPNs so each SPN maps to exactly one account.

.DESCRIPTION
    Searches the forest for every account that holds the given SPNs. The account named
    by -OwnerAccount (the account that actually runs the service) keeps them; the SPNs
    are removed from every other account. Finishes with a forest-wide duplicate scan
    (setspn -X -F).

.PARAMETER Spn
    SPNs that must be unique.

.PARAMETER OwnerAccount
    sAMAccountName of the account that runs the service and must keep the SPNs.

.EXAMPLE
    .\Repair-DuplicateSpn.ps1 -WhatIf

.NOTES
    Requires the ActiveDirectory module and rights to write servicePrincipalName.
    Static review; not executed on a lab host.
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [string[]]$Spn = @('MSSQLSvc/sql01.corp.example.com:1433', 'MSSQLSvc/sql01.corp.example.com'),
    [string]$OwnerAccount = 'svc-sql'
)

Import-Module ActiveDirectory -ErrorAction Stop
$gc = "$((Get-ADDomain).DNSRoot):3268"

foreach ($name in $Spn) {
    $holders = Get-ADObject -Server $gc -LDAPFilter "(servicePrincipalName=$name)" -Properties sAMAccountName, objectClass
    foreach ($holder in $holders) {
        if ($holder.sAMAccountName -eq $OwnerAccount) {
            Write-Verbose "$name stays on $($holder.sAMAccountName)"
            continue
        }
        if ($PSCmdlet.ShouldProcess($holder.DistinguishedName, "Remove SPN $name")) {
            Set-ADObject -Identity $holder.DistinguishedName -Remove @{ servicePrincipalName = $name }
        }
    }
}

# Verify: must report "found 0 group of duplicate SPNs."
& setspn.exe -X -F
foreach ($name in $Spn) { & setspn.exe -Q $name }
