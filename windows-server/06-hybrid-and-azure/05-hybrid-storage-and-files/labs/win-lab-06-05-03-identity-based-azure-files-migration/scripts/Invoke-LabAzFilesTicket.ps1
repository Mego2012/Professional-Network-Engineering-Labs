#Requires -Modules Az.Accounts, Az.Storage, ActiveDirectory
<#
.SYNOPSIS
    Instructor script for win-lab-06-05-03: injects one access ticket at a time.
.DESCRIPTION
    ANSWER KEY MATERIAL - learners should not read this file before the tickets are solved.
      1  Default share-level permission removed from the storage account
      2  Payroll folder ACL reset to inherited (over-exposure after a "clean-up")
      3  fin.user1 removed from G-Finance-Modify
      4  cifs SPN removed from the storage account's AD object (Kerberos fails)
    Run on SRV-FS01 as a member of Domain Admins with Z: mapped to the share by an identity that
    holds Storage File Data SMB Share Elevated Contributor (or a temporary key-based mount).
.EXAMPLE
    .\Invoke-LabAzFilesTicket.ps1 -Ticket 1,2,3,4 -StorageAccountName stlabid4821 -WhatIf
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)] [ValidateRange(1, 4)] [int[]] $Ticket,
    [Parameter(Mandatory)] [string] $StorageAccountName,
    [string] $ResourceGroupName = 'rg-lab-06-05-03',
    [string] $ShareRoot = 'Z:\'
)
$ErrorActionPreference = 'Stop'
$fqdn = "$StorageAccountName.file.core.windows.net"

switch ($Ticket) {
    1 {
        if ($PSCmdlet.ShouldProcess($StorageAccountName, 'Set default share-level permission to None')) {
            Set-AzStorageAccount -ResourceGroupName $ResourceGroupName -Name $StorageAccountName -DefaultSharePermission None | Out-Null
        }
    }
    2 {
        $payroll = Join-Path $ShareRoot 'Payroll'
        if ($PSCmdlet.ShouldProcess($payroll, 'Reset ACL to inherited (icacls /reset /T)')) {
            icacls $payroll /reset /T /Q | Out-Null
        }
    }
    3 {
        if ($PSCmdlet.ShouldProcess('G-Finance-Modify', 'Remove fin.user1')) {
            Remove-ADGroupMember -Identity G-Finance-Modify -Members fin.user1 -Confirm:$false
        }
    }
    4 {
        $obj = Get-ADComputer -Identity $StorageAccountName -Properties ServicePrincipalNames
        if ($PSCmdlet.ShouldProcess($obj.DistinguishedName, "Remove SPN cifs/$fqdn")) {
            Set-ADComputer -Identity $obj -ServicePrincipalNames @{ Remove = "cifs/$fqdn" }
        }
    }
}
Write-Output "Injected ticket(s): $($Ticket -join ', '). Ask the learner to run klist purge / log off before testing."
