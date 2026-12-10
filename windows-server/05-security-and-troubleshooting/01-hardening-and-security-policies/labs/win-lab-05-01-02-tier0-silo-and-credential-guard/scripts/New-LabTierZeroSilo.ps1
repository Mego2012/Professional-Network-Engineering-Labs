<#
.SYNOPSIS
    Creates the Tier 0 authentication policy, the Tier 0 authentication policy silo and the
    Kerberos armoring GPOs for the lab domain.

.DESCRIPTION
    1. Creates two GPOs: one linked to Domain Controllers that sets "KDC support for claims,
       compound authentication and Kerberos armoring" to Supported, and one linked to the domain
       that enables "Kerberos client support for claims, compound authentication and Kerberos
       armoring". Both are written as the registry values behind the Administrative Templates.
    2. Creates the authentication policy (TGT lifetime 240 minutes, users may only authenticate
       FROM devices that are members of the silo) and the silo itself.
    3. Grants silo access to, and assigns the silo to, the Tier 0 user accounts and the Tier 0
       computers (domain controllers and the PAW).
    Without -Enforce the policy and silo are created in AUDIT mode: nothing is blocked, the KDC
    only logs what it would block. Supports -WhatIf and -Confirm.

.PARAMETER SiloName
    Name of the authentication policy silo. Default: Tier0-Silo.

.PARAMETER PolicyName
    Name of the authentication policy. Default: Tier0-AuthPolicy.

.PARAMETER UserAccount
    Tier 0 user accounts (sAMAccountName) to place in the silo.

.PARAMETER ComputerAccount
    Tier 0 computers (name without $) to place in the silo, for example DC01 and PAW01.

.PARAMETER Enforce
    Create or switch the policy and silo to enforced mode.

.EXAMPLE
    .\New-LabTierZeroSilo.ps1 -UserAccount adm0-alice -ComputerAccount DC01, PAW01 -WhatIf

.EXAMPLE
    .\New-LabTierZeroSilo.ps1 -UserAccount adm0-alice -ComputerAccount DC01, PAW01 -Enforce -Verbose

.NOTES
    Lab: win-lab-05-01-02-tier0-silo-and-credential-guard. Run on DC01 as Domain Admin.
    Requires domain functional level Windows Server 2012 R2 or higher and the ActiveDirectory
    and GroupPolicy modules. Keep at least one break-glass Domain Admin OUTSIDE the silo.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [Parameter()]
    [ValidatePattern('^[A-Za-z0-9-]{3,64}$')]
    [string]$SiloName = 'Tier0-Silo',

    [Parameter()]
    [ValidatePattern('^[A-Za-z0-9-]{3,64}$')]
    [string]$PolicyName = 'Tier0-AuthPolicy',

    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string[]]$UserAccount,

    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string[]]$ComputerAccount,

    [Parameter()]
    [switch]$Enforce
)

Import-Module -Name ActiveDirectory, GroupPolicy -ErrorAction Stop
$domain = Get-ADDomain
$enforceFlag = [bool]$Enforce

try {
    # --- Kerberos armoring / claims GPOs --------------------------------------------------
    $gpoSpecs = @(
        @{ Name = 'SEC-T0-KDC-Armoring'; Target = $domain.DomainControllersContainer
           Key = 'HKLM\Software\Microsoft\Windows\CurrentVersion\Policies\System\KDC\Parameters' },
        @{ Name = 'SEC-T0-Client-Armoring'; Target = $domain.DistinguishedName
           Key = 'HKLM\Software\Microsoft\Windows\CurrentVersion\Policies\System\Kerberos\Parameters' }
    )
    foreach ($spec in $gpoSpecs) {
        if (-not (Get-GPO -Name $spec.Name -ErrorAction SilentlyContinue)) {
            if ($PSCmdlet.ShouldProcess($spec.Name, "Create GPO and link to $($spec.Target)")) {
                New-GPO -Name $spec.Name -Comment 'Lab 05-01-02: claims and Kerberos armoring' -ErrorAction Stop | Out-Null
                New-GPLink -Name $spec.Name -Target $spec.Target -ErrorAction Stop | Out-Null
            }
        }
        if ($PSCmdlet.ShouldProcess($spec.Name, 'Set EnableCbacAndArmor = 1')) {
            Set-GPRegistryValue -Name $spec.Name -Key $spec.Key -ValueName 'EnableCbacAndArmor' -Type DWord -Value 1 -ErrorAction Stop | Out-Null
        }
    }

    # --- Authentication policy -------------------------------------------------------------
    $sddl = 'O:SYG:SYD:(XA;OICI;CR;;;WD;(@USER.ad://ext/AuthenticationSilo == "{0}"))' -f $SiloName
    if (-not (Get-ADAuthenticationPolicy -Filter "Name -eq '$PolicyName'")) {
        if ($PSCmdlet.ShouldProcess($PolicyName, "Create authentication policy (enforced: $enforceFlag)")) {
            New-ADAuthenticationPolicy -Name $PolicyName -Description 'Tier 0: TGT 4 h, only from Tier 0 silo devices' `
                -UserTGTLifetimeMins 240 -UserAllowedToAuthenticateFrom $sddl `
                -Enforce:$enforceFlag -ProtectedFromAccidentalDeletion $true -ErrorAction Stop
        }
    }
    elseif ($PSCmdlet.ShouldProcess($PolicyName, "Set enforced = $enforceFlag")) {
        Set-ADAuthenticationPolicy -Identity $PolicyName -Enforce $enforceFlag -ErrorAction Stop
    }

    # --- Silo ----------------------------------------------------------------------------------
    if (-not (Get-ADAuthenticationPolicySilo -Filter "Name -eq '$SiloName'")) {
        if ($PSCmdlet.ShouldProcess($SiloName, "Create authentication policy silo (enforced: $enforceFlag)")) {
            New-ADAuthenticationPolicySilo -Name $SiloName -Description 'Tier 0 users, DCs and PAWs' `
                -UserAuthenticationPolicy $PolicyName -ComputerAuthenticationPolicy $PolicyName `
                -ServiceAuthenticationPolicy $PolicyName -Enforce:$enforceFlag `
                -ProtectedFromAccidentalDeletion $true -ErrorAction Stop
        }
    }
    elseif ($PSCmdlet.ShouldProcess($SiloName, "Set enforced = $enforceFlag")) {
        Set-ADAuthenticationPolicySilo -Identity $SiloName -Enforce $enforceFlag -ErrorAction Stop
    }

    # --- Members ---------------------------------------------------------------------------------
    foreach ($user in $UserAccount) {
        $adUser = Get-ADUser -Identity $user -ErrorAction Stop
        if ($PSCmdlet.ShouldProcess($user, "Grant access to and assign silo $SiloName")) {
            Grant-ADAuthenticationPolicySiloAccess -Identity $SiloName -Account $adUser -ErrorAction Stop
            Set-ADUser -Identity $adUser -AuthenticationPolicySilo $SiloName -ErrorAction Stop
        }
    }
    foreach ($computer in $ComputerAccount) {
        $adComputer = Get-ADComputer -Identity $computer -ErrorAction Stop
        if ($PSCmdlet.ShouldProcess($computer, "Grant access to and assign silo $SiloName")) {
            Grant-ADAuthenticationPolicySiloAccess -Identity $SiloName -Account $adComputer -ErrorAction Stop
            Set-ADComputer -Identity $adComputer -AuthenticationPolicySilo $SiloName -ErrorAction Stop
        }
    }

    Get-ADAuthenticationPolicySilo -Identity $SiloName -ErrorAction SilentlyContinue |
        Select-Object -Property Name, Enforce, UserAuthenticationPolicy, Members
}
catch {
    Write-Error -Message "Tier 0 silo configuration failed: $($_.Exception.Message)"
    exit 1
}
