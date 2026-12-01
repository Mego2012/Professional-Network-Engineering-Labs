<#
.SYNOPSIS
    Prepares AD DS for Windows LAPS and creates the LAPS GPO for the Servers OU.

.DESCRIPTION
    Runs on DC01 as a member of Schema Admins and Domain Admins:
      1. Extends the schema for Windows LAPS (Update-LapsADSchema, idempotent).
      2. Grants computers in the target OU permission to write their own password.
      3. Grants the reader group permission to read (and decrypt) passwords.
      4. Creates a GPO with the Windows LAPS policy registry values and links it.
    The GPO values are the registry-based policy under
    HKLM\Software\Microsoft\Windows\CurrentVersion\Policies\LAPS.

.PARAMETER TargetOU
    Distinguished name of the OU that contains managed servers.

.PARAMETER ReaderGroup
    Group allowed to read and decrypt LAPS passwords (domain\name form).

.PARAMETER GpoName
    Name of the GPO to create or update.

.PARAMETER PasswordAgeDays
    Maximum password age (1-365 days).

.EXAMPLE
    .\Enable-LabWindowsLaps.ps1 -TargetOU 'OU=Servers,DC=corp,DC=example,DC=com' -ReaderGroup 'CORP\GG-Tier1-Admins' -WhatIf

.NOTES
    Lab: win-lab-05-01-baseline-hardening-and-laps. Requires the LAPS, ActiveDirectory and
    GroupPolicy modules. Password encryption requires domain functional level 2016.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^OU=.+,DC=.+$')]
    [string]$TargetOU,

    [Parameter(Mandatory)]
    [ValidatePattern('^[^\\]+\\[^\\]+$')]
    [string]$ReaderGroup,

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$GpoName = 'SEC-WindowsLAPS-Servers',

    [Parameter()]
    [ValidateRange(1, 365)]
    [int]$PasswordAgeDays = 30
)

$policyKey = 'HKLM\Software\Microsoft\Windows\CurrentVersion\Policies\LAPS'

try {
    Import-Module -Name LAPS, ActiveDirectory, GroupPolicy -ErrorAction Stop

    if ($PSCmdlet.ShouldProcess('AD DS schema', 'Update-LapsADSchema')) {
        Update-LapsADSchema -Confirm:$false -ErrorAction Stop
    }
    if ($PSCmdlet.ShouldProcess($TargetOU, 'Grant computer self-permission and reader permission')) {
        Set-LapsADComputerSelfPermission -Identity $TargetOU -ErrorAction Stop | Out-Null
        Set-LapsADReadPasswordPermission -Identity $TargetOU -AllowedPrincipals $ReaderGroup -ErrorAction Stop | Out-Null
    }

    if ($PSCmdlet.ShouldProcess($GpoName, "Create/update LAPS GPO and link to $TargetOU")) {
        $gpo = Get-GPO -Name $GpoName -ErrorAction SilentlyContinue
        if (-not $gpo) {
            $gpo = New-GPO -Name $GpoName -Comment 'Windows LAPS policy for Tier 1 servers (lab 05-01)'
        }
        # BackupDirectory: 0 = disabled, 1 = Microsoft Entra ID, 2 = Active Directory
        $values = [ordered]@{
            BackupDirectory                = 2
            PasswordAgeDays                = $PasswordAgeDays
            PasswordLength                 = 20
            PasswordComplexity             = 4
            ADPasswordEncryptionEnabled    = 1
            PostAuthenticationResetDelay   = 8
            PostAuthenticationActions      = 3
        }
        foreach ($name in $values.Keys) {
            Set-GPRegistryValue -Name $GpoName -Key $policyKey -ValueName $name -Type DWord -Value $values[$name] | Out-Null
        }
        Set-GPRegistryValue -Name $GpoName -Key $policyKey -ValueName 'ADPasswordEncryptionPrincipal' -Type String -Value $ReaderGroup | Out-Null

        $linked = (Get-GPInheritance -Target $TargetOU).GpoLinks | Where-Object -FilterScript { $_.DisplayName -eq $GpoName }
        if (-not $linked) {
            New-GPLink -Guid $gpo.Id -Target $TargetOU -LinkEnabled Yes | Out-Null
        }
    }
    Write-Output -InputObject "Windows LAPS prepared for $TargetOU. On each server run: Invoke-LapsPolicyProcessing"
}
catch {
    Write-Error -Message "Windows LAPS deployment failed: $($_.Exception.Message)"
    exit 1
}
