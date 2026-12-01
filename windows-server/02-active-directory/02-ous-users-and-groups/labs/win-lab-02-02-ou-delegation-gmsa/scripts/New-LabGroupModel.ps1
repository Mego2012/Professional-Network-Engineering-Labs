<#
.SYNOPSIS
    Creates the AGDLP group model for the lab (role global groups, resource domain local groups).

.DESCRIPTION
    Implements Task 3 of lab win-lab-02-02-ou-delegation-gmsa. Run on DC01 as a Domain
    Admin. All groups go to OU=Groups,OU=Corp.

    Global (role) groups:      GG-Finance-Users, GG-Sales-Users, GG-IT-Users,
                               GG-HelpDesk, GG-WebServers (computer group for the gMSA)
    Domain local (resource):   DL-FS01-Finance-RW, DL-FS01-Finance-RO,
                               DL-FS01-Sales-RW, DL-FS01-Public-RO
    Nesting (AGDLP):           GG-Finance-Users -> DL-FS01-Finance-RW
                               GG-Sales-Users   -> DL-FS01-Sales-RW, DL-FS01-Finance-RO
                               GG-Finance/Sales/IT-Users -> DL-FS01-Public-RO
    GG-HelpDesk receives eevans (Service Desk Analyst) if that user exists.

.PARAMETER GroupOU
    Distinguished name of the OU for the groups.

.EXAMPLE
    .\New-LabGroupModel.ps1 -WhatIf

.NOTES
    Lab: win-lab-02-02-ou-delegation-gmsa. Validation status: static review.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidatePattern('^OU=.+,DC=.+$')]
    [string]$GroupOU = 'OU=Groups,OU=Corp,DC=corp,DC=example,DC=com'
)

#Requires -Modules ActiveDirectory
$ErrorActionPreference = 'Stop'

$groups = @(
    @{ Name = 'GG-Finance-Users'; Scope = 'Global'; Description = 'Role: Finance staff' }
    @{ Name = 'GG-Sales-Users'; Scope = 'Global'; Description = 'Role: Sales staff' }
    @{ Name = 'GG-IT-Users'; Scope = 'Global'; Description = 'Role: IT staff' }
    @{ Name = 'GG-HelpDesk'; Scope = 'Global'; Description = 'Role: Service desk - password reset delegation' }
    @{ Name = 'GG-WebServers'; Scope = 'Global'; Description = 'Computers allowed to retrieve gmsaWeb password' }
    @{ Name = 'DL-FS01-Finance-RW'; Scope = 'DomainLocal'; Description = 'Resource: \\FS01\Finance Modify' }
    @{ Name = 'DL-FS01-Finance-RO'; Scope = 'DomainLocal'; Description = 'Resource: \\FS01\Finance Read' }
    @{ Name = 'DL-FS01-Sales-RW'; Scope = 'DomainLocal'; Description = 'Resource: \\FS01\Sales Modify' }
    @{ Name = 'DL-FS01-Public-RO'; Scope = 'DomainLocal'; Description = 'Resource: \\FS01\Public Read' }
)

$nesting = @{
    'DL-FS01-Finance-RW' = @('GG-Finance-Users')
    'DL-FS01-Finance-RO' = @('GG-Sales-Users')
    'DL-FS01-Sales-RW'   = @('GG-Sales-Users')
    'DL-FS01-Public-RO'  = @('GG-Finance-Users', 'GG-Sales-Users', 'GG-IT-Users')
}

foreach ($g in $groups) {
    if (Get-ADGroup -Filter "Name -eq '$($g.Name)'") { continue }
    if ($PSCmdlet.ShouldProcess($g.Name, "Create $($g.Scope) security group")) {
        New-ADGroup -Name $g.Name -SamAccountName $g.Name -GroupScope $g.Scope -GroupCategory Security `
            -Path $GroupOU -Description $g.Description
    }
}

foreach ($dl in $nesting.Keys) {
    $current = @(Get-ADGroupMember -Identity $dl -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name)
    $toAdd = $nesting[$dl] | Where-Object { $_ -notin $current }
    if ($toAdd -and $PSCmdlet.ShouldProcess($dl, "Nest $($toAdd -join ', ')")) {
        Add-ADGroupMember -Identity $dl -Members $toAdd
    }
}

if ((Get-ADUser -Filter "SamAccountName -eq 'eevans'") -and $PSCmdlet.ShouldProcess('GG-HelpDesk', 'Add eevans')) {
    Add-ADGroupMember -Identity GG-HelpDesk -Members eevans
}

Get-ADGroup -SearchBase $GroupOU -Filter * -ErrorAction SilentlyContinue |
    Select-Object Name, GroupScope,
        @{ Name = 'Members'; Expression = { (Get-ADGroupMember $_ | Select-Object -ExpandProperty Name) -join ', ' } }
