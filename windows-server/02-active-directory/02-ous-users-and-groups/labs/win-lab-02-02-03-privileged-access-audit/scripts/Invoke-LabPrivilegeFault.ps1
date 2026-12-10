<#
.SYNOPSIS
    Injects the privileged-access findings of lab win-lab-02-02-03 into corp.example.com (instructor script).

.DESCRIPTION
    Run on DC01 (PDC emulator) as a Domain Admin. Faults:
      A  ffischer added to Domain Admins, SDProp run, then removed - adminCount=1 and broken inheritance remain
      B  GG-HelpDesk granted GenericAll on OU=Users,OU=Corp (excessive delegation); eevans added to Account Operators
      C  PSO 'PSO-Admins' (precedence 10) linked to a DISTRIBUTION group GD-Admins containing ffischer
      D  PSO 'PSO-Legacy' (precedence 5, 6 characters, no complexity) linked to GG-IT-Users
    Each step honours -WhatIf.

.PARAMETER Fault
    A, B, C or D.

.EXAMPLE
    'A','B','C','D' | ForEach-Object { .\Invoke-LabPrivilegeFault.ps1 -Fault $_ -WhatIf }

.NOTES
    Lab: win-lab-02-02-03-privileged-access-audit. Validation status: static review - not executed.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateSet('A', 'B', 'C', 'D')]
    [string]$Fault
)

$ErrorActionPreference = 'Stop'
Import-Module ActiveDirectory
$groupsOU = 'OU=Groups,OU=Corp,DC=corp,DC=example,DC=com'

switch ($Fault) {
    'A' {
        if ($PSCmdlet.ShouldProcess('ffischer', 'Add to Domain Admins, run SDProp, remove again')) {
            Add-ADGroupMember -Identity 'Domain Admins' -Members ffischer
            $root = [ADSI]'LDAP://RootDSE'
            $root.Put('runProtectAdminGroupsTask', 1); $root.SetInfo()
            Start-Sleep -Seconds 30
            Remove-ADGroupMember -Identity 'Domain Admins' -Members ffischer -Confirm:$false
        }
    }
    'B' {
        if ($PSCmdlet.ShouldProcess('OU=Users,OU=Corp', 'Grant GG-HelpDesk GenericAll; add eevans to Account Operators')) {
            & dsacls.exe 'OU=Users,OU=Corp,DC=corp,DC=example,DC=com' /I:T /G 'CORP\GG-HelpDesk:GA' | Out-Null
            Add-ADGroupMember -Identity 'Account Operators' -Members eevans
        }
    }
    'C' {
        if ($PSCmdlet.ShouldProcess('PSO-Admins', 'Create PSO and apply it to distribution group GD-Admins')) {
            New-ADGroup -Name GD-Admins -GroupScope Global -GroupCategory Distribution -Path $groupsOU
            Add-ADGroupMember -Identity GD-Admins -Members ffischer
            New-ADFineGrainedPasswordPolicy -Name PSO-Admins -Precedence 10 -MinPasswordLength 16 -ComplexityEnabled $true `
                -PasswordHistoryCount 24 -MaxPasswordAge (New-TimeSpan -Days 180) -MinPasswordAge (New-TimeSpan -Days 1) `
                -LockoutThreshold 5 -LockoutDuration (New-TimeSpan -Minutes 30) -LockoutObservationWindow (New-TimeSpan -Minutes 30) `
                -ReversibleEncryptionEnabled $false
            Add-ADFineGrainedPasswordPolicySubject -Identity PSO-Admins -Subjects GD-Admins
        }
    }
    'D' {
        if ($PSCmdlet.ShouldProcess('PSO-Legacy', 'Create weak PSO with precedence 5 for GG-IT-Users')) {
            New-ADFineGrainedPasswordPolicy -Name PSO-Legacy -Precedence 5 -MinPasswordLength 6 -ComplexityEnabled $false `
                -PasswordHistoryCount 0 -MaxPasswordAge (New-TimeSpan -Days 0) -MinPasswordAge (New-TimeSpan -Days 0) `
                -LockoutThreshold 0 -ReversibleEncryptionEnabled $false
            Add-ADFineGrainedPasswordPolicySubject -Identity PSO-Legacy -Subjects GG-IT-Users
        }
    }
}
