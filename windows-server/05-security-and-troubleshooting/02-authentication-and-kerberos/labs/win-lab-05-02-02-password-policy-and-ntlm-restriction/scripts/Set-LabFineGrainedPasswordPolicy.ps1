<#
.SYNOPSIS
    Creates or updates the lab fine-grained password policies (PSOs) and applies them to groups.

.DESCRIPTION
    Creates two password settings objects in corp.example.com:
      PSO-Admins           precedence 10, minimum 16 characters, complexity, 5 bad attempts,
                           30 minutes lockout, maximum age 180 days -> applied to the admin group
      PSO-ServiceAccounts  precedence 20, minimum 24 characters, no lockout (a locked service
                           account is a self-inflicted outage), maximum age 365 days -> applied
                           to the service-account group
    Existing PSOs are updated to these values. Then the resultant policy of a sample user from
    each group is shown. Requires domain functional level 2008 or higher. Supports -WhatIf.

.PARAMETER AdminGroup
    Group that receives PSO-Admins. Default: GG-Tier0-Admins.

.PARAMETER ServiceGroup
    Group that receives PSO-ServiceAccounts. Default: GG-ServiceAccounts.

.EXAMPLE
    .\Set-LabFineGrainedPasswordPolicy.ps1 -WhatIf

.EXAMPLE
    .\Set-LabFineGrainedPasswordPolicy.ps1 -AdminGroup GG-Tier0-Admins -ServiceGroup GG-ServiceAccounts -Verbose

.NOTES
    Lab: win-lab-05-02-02-password-policy-and-ntlm-restriction. Run on DC01 as Domain Admin.
    PSOs apply to users and GLOBAL security groups only, never to OUs.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
param(
    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$AdminGroup = 'GG-Tier0-Admins',

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$ServiceGroup = 'GG-ServiceAccounts'
)

Import-Module -Name ActiveDirectory -ErrorAction Stop

$policies = @(
    @{ Name = 'PSO-Admins'; Group = $AdminGroup; Settings = @{
            Precedence = 10; MinPasswordLength = 16; ComplexityEnabled = $true; PasswordHistoryCount = 24
            MinPasswordAge = (New-TimeSpan -Days 1); MaxPasswordAge = (New-TimeSpan -Days 180)
            LockoutThreshold = 5; LockoutDuration = (New-TimeSpan -Minutes 30); LockoutObservationWindow = (New-TimeSpan -Minutes 30)
            ReversibleEncryptionEnabled = $false } },
    @{ Name = 'PSO-ServiceAccounts'; Group = $ServiceGroup; Settings = @{
            Precedence = 20; MinPasswordLength = 24; ComplexityEnabled = $true; PasswordHistoryCount = 24
            MinPasswordAge = (New-TimeSpan -Days 0); MaxPasswordAge = (New-TimeSpan -Days 365)
            LockoutThreshold = 0; ReversibleEncryptionEnabled = $false } }
)

try {
    foreach ($p in $policies) {
        $settings = $p.Settings
        $group = Get-ADGroup -Identity $p.Group -ErrorAction Stop
        if ($group.GroupScope -ne 'Global') { throw "$($p.Group) must be a global security group to receive a PSO." }

        if (Get-ADFineGrainedPasswordPolicy -Filter "Name -eq '$($p.Name)'") {
            if ($PSCmdlet.ShouldProcess($p.Name, 'Update fine-grained password policy')) {
                Set-ADFineGrainedPasswordPolicy -Identity $p.Name @settings -ErrorAction Stop
            }
        }
        elseif ($PSCmdlet.ShouldProcess($p.Name, 'Create fine-grained password policy')) {
            New-ADFineGrainedPasswordPolicy -Name $p.Name -ProtectedFromAccidentalDeletion $true @settings -ErrorAction Stop
        }

        if ($PSCmdlet.ShouldProcess($p.Name, "Apply to $($p.Group)")) {
            Add-ADFineGrainedPasswordPolicySubject -Identity $p.Name -Subjects $group -ErrorAction Stop
        }

        $sample = Get-ADGroupMember -Identity $group | Where-Object objectClass -EQ 'user' | Select-Object -First 1
        if ($sample) {
            $resultant = Get-ADUserResultantPasswordPolicy -Identity $sample.SamAccountName
            [pscustomobject]@{
                SampleUser      = $sample.SamAccountName
                ResultantPolicy = if ($resultant) { $resultant.Name } else { 'Default Domain Policy' }
                MinLength       = $resultant.MinPasswordLength
                Lockout         = $resultant.LockoutThreshold
            }
        }
    }
}
catch {
    Write-Error -Message "PSO configuration failed: $($_.Exception.Message)"
    exit 1
}
