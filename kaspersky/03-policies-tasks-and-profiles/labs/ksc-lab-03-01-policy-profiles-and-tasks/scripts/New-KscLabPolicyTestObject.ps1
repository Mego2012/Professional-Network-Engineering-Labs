<#
.SYNOPSIS
    Creates the AD objects used by the KES policy profile activation rules in lab 03-01.

.DESCRIPTION
    Run on DC01. Idempotent; supports -WhatIf / -Confirm. Creates:
      * OU=Users,OU=HQ           - container for lab users
      * Global security group GG-Developers (activation rule of profile "Developers")
      * Global security group GG-Kiosk-Devices containing computer CL02 (optional second
        activation option besides the KSC tag "kiosk")
      * User dev01 (member of GG-Developers) - log on to CL01 with this user so KSC records
        dev01 as the device owner / last logged-on user
      * User kiosk01 (not a member) - log on to CL02
    Passwords are read with Read-Host -AsSecureString; nothing is stored.

.PARAMETER DomainDn
    Distinguished name of the domain.

.PARAMETER KioskComputer
    Computer account added to GG-Kiosk-Devices.

.EXAMPLE
    .\New-KscLabPolicyTestObject.ps1 -WhatIf

.EXAMPLE
    .\New-KscLabPolicyTestObject.ps1

.NOTES
    Lab: ksc-lab-03-01-policy-profiles-and-tasks. Validation status: static review.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$DomainDn = 'DC=corp,DC=example,DC=com',
    [string]$KioskComputer = 'CL02'
)

#Requires -Modules ActiveDirectory
$ErrorActionPreference = 'Stop'

$hq = "OU=HQ,$DomainDn"
$usersOu = "OU=Users,$hq"
if (-not (Get-ADOrganizationalUnit -Filter "DistinguishedName -eq '$usersOu'" -ErrorAction SilentlyContinue)) {
    if ($PSCmdlet.ShouldProcess($usersOu, 'Create OU')) {
        New-ADOrganizationalUnit -Name Users -Path $hq -ProtectedFromAccidentalDeletion $true
    }
}

foreach ($g in 'GG-Developers', 'GG-Kiosk-Devices') {
    if (-not (Get-ADGroup -Filter "Name -eq '$g'")) {
        if ($PSCmdlet.ShouldProcess($g, 'Create global security group')) {
            New-ADGroup -Name $g -GroupScope Global -GroupCategory Security -Path $usersOu `
                -Description 'Used by a KES policy profile activation rule (KSC lab 03-01)'
        }
    }
}

foreach ($u in @(
        @{ Sam = 'dev01'; Name = 'Developer 01'; Groups = @('GG-Developers') },
        @{ Sam = 'kiosk01'; Name = 'Kiosk User 01'; Groups = @() })) {
    if (-not (Get-ADUser -Filter "SamAccountName -eq '$($u.Sam)'")) {
        if ($PSCmdlet.ShouldProcess($u.Sam, 'Create user')) {
            $pw = Read-Host -Prompt "Initial password for $($u.Sam)" -AsSecureString
            New-ADUser -Name $u.Name -SamAccountName $u.Sam -UserPrincipalName "$($u.Sam)@corp.example.com" `
                -Path $usersOu -AccountPassword $pw -Enabled $true -ChangePasswordAtLogon $false
        }
    }
    foreach ($g in $u.Groups) {
        if ($PSCmdlet.ShouldProcess("$($u.Sam) -> $g", 'Add group member')) {
            Add-ADGroupMember -Identity $g -Members $u.Sam
        }
    }
}

$comp = Get-ADComputer -Filter "Name -eq '$KioskComputer'"
if ($comp -and $PSCmdlet.ShouldProcess("$KioskComputer -> GG-Kiosk-Devices", 'Add computer to group')) {
    Add-ADGroupMember -Identity 'GG-Kiosk-Devices' -Members $comp
}
elseif (-not $comp) {
    Write-Warning "Computer $KioskComputer not found; join it to the domain first."
}

Get-ADGroupMember -Identity 'GG-Developers' -ErrorAction SilentlyContinue | Select-Object Name, ObjectClass |
    Format-Table -AutoSize | Out-String | Write-Output
