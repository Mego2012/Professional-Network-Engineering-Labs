<#
.SYNOPSIS
    Reproduces TS-WIN-004: registers the SQL Server SPNs on two accounts.

.DESCRIPTION
    Lab-only fault injection. The SQL Server instance on SQL01 runs as the domain
    account CORP\svc-sql, which correctly owns the MSSQLSvc SPNs. This script also
    adds the same SPNs to the SQL01 computer account (as happens when someone runs
    the service as LocalSystem/NetworkService once, or registers SPNs by hand on the
    wrong object). The KDC then finds duplicates and cannot issue a ticket reliably.

.PARAMETER ComputerAccount
    Computer account that wrongly receives the SPNs.

.PARAMETER Spn
    SPNs to duplicate.

.EXAMPLE
    .\Set-LabDuplicateSpn.ps1 -WhatIf

.NOTES
    Requires rights to write servicePrincipalName (Domain Admins in the lab).
    Static review; not executed on a lab host.
#>
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param(
    [string]$ComputerAccount = 'SQL01',
    [string[]]$Spn = @('MSSQLSvc/sql01.corp.example.com:1433', 'MSSQLSvc/sql01.corp.example.com')
)

Import-Module ActiveDirectory -ErrorAction Stop
$computer = Get-ADComputer -Identity $ComputerAccount -Properties servicePrincipalName

foreach ($name in $Spn) {
    if ($computer.servicePrincipalName -contains $name) {
        Write-Verbose "$name already present on $ComputerAccount"
        continue
    }
    if ($PSCmdlet.ShouldProcess($computer.DistinguishedName, "Add SPN $name (creates duplicate)")) {
        # setspn -A skips the duplicate check that setspn -S performs; that is the point of this fault.
        Set-ADComputer -Identity $computer -ServicePrincipalNames @{ Add = $name }
    }
}
