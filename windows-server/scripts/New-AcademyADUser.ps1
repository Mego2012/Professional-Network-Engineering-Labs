<#
.SYNOPSIS
    Creates one Active Directory user with a secure initial password.

.DESCRIPTION
    Creates a user in the given OU with UPN <SamAccountName>@<UpnSuffix>, optional department,
    title and group memberships, and forces a password change at first logon.

    The initial password is obtained in one of three ways (never as plain text parameter):
      - -InitialPassword <SecureString> (for example from Read-Host -AsSecureString),
      - -GeneratePassword: a random 16+ character password is generated with a cryptographic
        RNG and displayed ONCE on the console (written with [Console]::WriteLine so it is not
        captured by Start-Transcript, the pipeline or the CSV log),
      - neither: the script prompts with Read-Host -AsSecureString.

    The script is idempotent: if the account already exists nothing is changed and a warning
    is logged. Every action is appended to a CSV log.

.PARAMETER SamAccountName
    Pre-Windows 2000 logon name (1-20 characters, no reserved characters).

.PARAMETER GivenName
    First name.

.PARAMETER Surname
    Last name.

.PARAMETER Path
    Distinguished name of the target OU.

.PARAMETER Department
    Optional department attribute.

.PARAMETER Title
    Optional job title attribute.

.PARAMETER Group
    Optional groups to add the user to (sAMAccountName or DN).

.PARAMETER UpnSuffix
    UPN suffix, default corp.example.com.

.PARAMETER InitialPassword
    Initial password as SecureString.

.PARAMETER GeneratePassword
    Generate a random password and show it once.

.PARAMETER PasswordLength
    Length of a generated password (16-64).

.PARAMETER Server
    Optional domain controller to target.

.PARAMETER LogPath
    CSV log file. Default: logs\New-AcademyADUser-<date>.csv next to the script.

.EXAMPLE
    .\New-AcademyADUser.ps1 -SamAccountName jdoe -GivenName John -Surname Doe -Path 'OU=Staff,DC=corp,DC=example,DC=com' -GeneratePassword -WhatIf

.EXAMPLE
    $pw = Read-Host -Prompt 'Initial password' -AsSecureString
    .\New-AcademyADUser.ps1 -SamAccountName asmith -GivenName Alex -Surname Smith -Path 'OU=Sales,OU=Staff,DC=corp,DC=example,DC=com' -Department Sales -Group GG-Sales -InitialPassword $pw

.NOTES
    Requires the ActiveDirectory module (RSAT) and permission to create users in the OU.
#>
[CmdletBinding(SupportsShouldProcess, DefaultParameterSetName = 'Prompt')]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^[^"/\\\[\]:;|=,+*?<>@ ][^"/\\\[\]:;|=,+*?<>@]{0,19}$')]
    [string]$SamAccountName,

    [Parameter(Mandatory)]
    [ValidateLength(1, 64)]
    [string]$GivenName,

    [Parameter(Mandatory)]
    [ValidateLength(1, 64)]
    [string]$Surname,

    [Parameter(Mandatory)]
    [ValidatePattern('^OU=.+,DC=.+$')]
    [string]$Path,

    [Parameter()]
    [ValidateLength(0, 64)]
    [string]$Department,

    [Parameter()]
    [ValidateLength(0, 128)]
    [string]$Title,

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string[]]$Group,

    [Parameter()]
    [ValidatePattern('^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$')]
    [string]$UpnSuffix = 'corp.example.com',

    [Parameter(Mandatory, ParameterSetName = 'Supplied')]
    [ValidateNotNull()]
    [securestring]$InitialPassword,

    [Parameter(Mandatory, ParameterSetName = 'Generated')]
    [switch]$GeneratePassword,

    [Parameter(ParameterSetName = 'Generated')]
    [ValidateRange(16, 64)]
    [int]$PasswordLength = 16,

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$Server,

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$LogPath = (Join-Path -Path (Join-Path -Path $PSScriptRoot -ChildPath 'logs') -ChildPath ('New-AcademyADUser-{0:yyyyMMdd}.csv' -f (Get-Date)))
)

Import-Module -Name (Join-Path -Path $PSScriptRoot -ChildPath 'AcademyCommon.psm1') -Force -ErrorAction Stop

$adParams = @{}
if ($Server) { $adParams.Server = $Server }

try {
    Import-Module -Name ActiveDirectory -ErrorAction Stop

    $existing = Get-ADUser @adParams -Filter "SamAccountName -eq '$SamAccountName'" -ErrorAction Stop
    if ($existing) {
        Write-Warning -Message "User $SamAccountName already exists ($($existing.DistinguishedName)); no change made."
        Write-AcademyLog -Path $LogPath -Level Warning -Target $SamAccountName -Message 'Already exists - skipped'
        return
    }

    $generatedChars = $null
    switch ($PSCmdlet.ParameterSetName) {
        'Supplied' { $securePassword = $InitialPassword }
        'Generated' {
            $generatedChars = Get-AcademyGeneratedPassword -Length $PasswordLength
            $securePassword = ConvertTo-AcademySecureString -Character $generatedChars
        }
        default { $securePassword = Read-Host -Prompt "Initial password for $SamAccountName" -AsSecureString }
    }

    $displayName = "$GivenName $Surname"
    $newUser = @{
        Name                  = $displayName
        DisplayName           = $displayName
        GivenName             = $GivenName
        Surname               = $Surname
        SamAccountName        = $SamAccountName
        UserPrincipalName     = "$SamAccountName@$UpnSuffix"
        Path                  = $Path
        AccountPassword       = $securePassword
        Enabled               = $true
        ChangePasswordAtLogon = $true
        ErrorAction           = 'Stop'
    }
    if ($Department) { $newUser.Department = $Department }
    if ($Title) { $newUser.Title = $Title }

    if ($PSCmdlet.ShouldProcess("$SamAccountName in $Path", 'Create AD user')) {
        New-ADUser @adParams @newUser
        Write-AcademyLog -Path $LogPath -Level Change -Target $SamAccountName -Message "Created in $Path (ChangePasswordAtLogon)"

        foreach ($g in $Group) {
            try {
                Add-ADGroupMember @adParams -Identity $g -Members $SamAccountName -ErrorAction Stop
                Write-AcademyLog -Path $LogPath -Level Change -Target $SamAccountName -Message "Added to group $g"
            }
            catch {
                Write-Warning -Message "Could not add $SamAccountName to ${g}: $($_.Exception.Message)"
                Write-AcademyLog -Path $LogPath -Level Error -Target $SamAccountName -Message "Group $g failed: $($_.Exception.Message)"
            }
        }

        if ($generatedChars) {
            # Shown once on the console only: not in the pipeline, the transcript or the log.
            [Console]::WriteLine("Initial password for ${SamAccountName}: $(-join $generatedChars)  (must be changed at first logon)")
            [Array]::Clear($generatedChars, 0, $generatedChars.Length)
        }
    }
    else {
        Write-AcademyLog -Path $LogPath -Level WhatIf -Target $SamAccountName -Message "Would create in $Path"
    }

    [pscustomobject]@{
        SamAccountName    = $SamAccountName
        UserPrincipalName = "$SamAccountName@$UpnSuffix"
        Path              = $Path
        Groups            = ($Group -join ';')
        Created           = -not $WhatIfPreference
    }
}
catch {
    Write-AcademyLog -Path $LogPath -Level Error -Target $SamAccountName -Message $_.Exception.Message
    Write-Error -Message "Failed to create ${SamAccountName}: $($_.Exception.Message)"
    exit 1
}
