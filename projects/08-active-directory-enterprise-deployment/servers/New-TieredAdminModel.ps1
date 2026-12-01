<#
.SYNOPSIS
    Creates the OU structure, tiered administration groups, delegations and RODC
    password replication groups for project 08-active-directory-enterprise-deployment.

.DESCRIPTION
    OU model (OU=CORP under the domain root):
        Admin\Tier0\{Accounts,Groups,PAW}   - Domain/Enterprise admins, DC admins, PAWs
        Admin\Tier1\{Accounts,Groups}       - server admins
        Admin\Tier2\{Accounts,Groups}       - help desk / workstation admins
        Servers                              - Tier 1 member servers
        Sites\HQ|BR1|BR2\{Users,Computers}   - Tier 2 objects, delegated per site
    Domain controllers stay in the built-in Domain Controllers OU (Tier 0).

    Delegations (dsacls, inheritable to descendant objects only):
        GG-T2-Helpdesk-<site>  reset password + unlock (lockoutTime) on users in Sites\<site>\Users
        GG-T2-Desktop-<site>   create/delete computer objects in Sites\<site>\Computers
        GG-T1-Server-Admins    full control on OU=Servers

    RODC (BR2): GG-RODC-Allowed-BR2 (users/computers whose secrets may be cached),
    GG-T1-RODC-Admins-BR2 (local admin of RODC01 without domain rights).
    Tier 0 accounts are added to "Denied RODC Password Replication Group".
    Also enables the AD Recycle Bin (irreversible, forest-wide).

    Static review only - not executed on an emulator.

.EXAMPLE
    .\New-TieredAdminModel.ps1 -WhatIf

.EXAMPLE
    .\New-TieredAdminModel.ps1 -Verbose
#>
#Requires -Version 5.1
#Requires -Modules ActiveDirectory
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
param(
    [ValidateNotNullOrEmpty()][string[]]$Sites = @('HQ', 'BR1', 'BR2'),
    [switch]$SkipRecycleBin
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$domain = Get-ADDomain
$root = $domain.DistinguishedName
$netbios = $domain.NetBIOSName

function New-OuPath {
    [CmdletBinding(SupportsShouldProcess = $true)]
    param([Parameter(Mandatory = $true)][string]$RelativePath, [Parameter(Mandatory = $true)][string]$Base)
    # RelativePath like 'CORP/Admin/Tier0' - created top-down
    $parent = $Base
    foreach ($name in $RelativePath -split '/') {
        $dn = "OU=$name,$parent"
        if (-not (Get-ADOrganizationalUnit -Filter "DistinguishedName -eq '$dn'" -ErrorAction SilentlyContinue) -and
            $PSCmdlet.ShouldProcess($dn, 'Create OU')) {
            New-ADOrganizationalUnit -Name $name -Path $parent -ProtectedFromAccidentalDeletion $true
        }
        $parent = $dn
    }
    return $parent
}

function New-SecurityGroup {
    [CmdletBinding(SupportsShouldProcess = $true)]
    param([string]$Name, [string]$Path, [string]$Description)
    if (-not (Get-ADGroup -Filter "Name -eq '$Name'" -ErrorAction SilentlyContinue) -and
        $PSCmdlet.ShouldProcess($Name, "Create group in $Path")) {
        New-ADGroup -Name $Name -GroupScope Global -GroupCategory Security -Path $Path -Description $Description
    }
}

# ---------------- OUs ----------------
$paths = @{}
foreach ($t in 'Tier0', 'Tier1', 'Tier2') {
    foreach ($leaf in 'Accounts', 'Groups') { $paths["$t/$leaf"] = New-OuPath -RelativePath "CORP/Admin/$t/$leaf" -Base $root }
}
$paths['Tier0/PAW'] = New-OuPath -RelativePath 'CORP/Admin/Tier0/PAW' -Base $root
$paths['Servers'] = New-OuPath -RelativePath 'CORP/Servers' -Base $root
foreach ($s in $Sites) {
    $paths["$s/Users"] = New-OuPath -RelativePath "CORP/Sites/$s/Users" -Base $root
    $paths["$s/Computers"] = New-OuPath -RelativePath "CORP/Sites/$s/Computers" -Base $root
}

# ---------------- Groups ----------------
New-SecurityGroup -Name 'GG-T0-DC-Admins' -Path $paths['Tier0/Groups'] -Description 'Tier 0: administer DCs (nested in Domain Admins only during changes)'
New-SecurityGroup -Name 'GG-T0-PAW-Users' -Path $paths['Tier0/Groups'] -Description 'Tier 0: allowed to log on to PAWs'
New-SecurityGroup -Name 'GG-T1-Server-Admins' -Path $paths['Tier1/Groups'] -Description 'Tier 1: administer member servers'
foreach ($s in $Sites) {
    New-SecurityGroup -Name "GG-T2-Helpdesk-$s" -Path $paths['Tier2/Groups'] -Description "Tier 2: reset passwords for $s users"
    New-SecurityGroup -Name "GG-T2-Desktop-$s" -Path $paths['Tier2/Groups'] -Description "Tier 2: manage $s computer objects"
}
New-SecurityGroup -Name 'GG-RODC-Allowed-BR2' -Path $paths['Tier1/Groups'] -Description 'Accounts whose secrets RODC01 may cache'
New-SecurityGroup -Name 'GG-T1-RODC-Admins-BR2' -Path $paths['Tier1/Groups'] -Description 'Delegated local admins of RODC01'

# ---------------- Delegations ----------------
foreach ($s in $Sites) {
    $usersOu = $paths["$s/Users"]
    $compOu = $paths["$s/Computers"]
    if ($PSCmdlet.ShouldProcess($usersOu, "Delegate password reset/unlock to GG-T2-Helpdesk-$s")) {
        & dsacls.exe $usersOu /I:S /G "$netbios\GG-T2-Helpdesk-${s}:CA;Reset Password;user" | Out-Null
        & dsacls.exe $usersOu /I:S /G "$netbios\GG-T2-Helpdesk-${s}:RPWP;lockoutTime;user" | Out-Null
        & dsacls.exe $usersOu /I:S /G "$netbios\GG-T2-Helpdesk-${s}:RPWP;pwdLastSet;user" | Out-Null
    }
    if ($PSCmdlet.ShouldProcess($compOu, "Delegate computer create/delete to GG-T2-Desktop-$s")) {
        & dsacls.exe $compOu /I:T /G "$netbios\GG-T2-Desktop-${s}:CCDC;computer" | Out-Null
        & dsacls.exe $compOu /I:S /G "$netbios\GG-T2-Desktop-${s}:GA;;computer" | Out-Null
    }
}
if ($PSCmdlet.ShouldProcess($paths['Servers'], 'Delegate full control to GG-T1-Server-Admins')) {
    & dsacls.exe $paths['Servers'] /I:T /G "$netbios\GG-T1-Server-Admins:GA" | Out-Null
}

# ---------------- RODC password replication policy hygiene ----------------
foreach ($t0 in 'Domain Admins', 'Enterprise Admins', 'GG-T0-DC-Admins', 'GG-T0-PAW-Users') {
    if ($PSCmdlet.ShouldProcess('Denied RODC Password Replication Group', "Add $t0")) {
        Add-ADGroupMember -Identity 'Denied RODC Password Replication Group' -Members $t0 -ErrorAction SilentlyContinue
    }
}

# ---------------- AD Recycle Bin ----------------
if (-not $SkipRecycleBin) {
    $feature = Get-ADOptionalFeature -Filter "Name -eq 'Recycle Bin Feature'"
    if (-not $feature.EnabledScopes -and $PSCmdlet.ShouldProcess($domain.Forest, 'Enable AD Recycle Bin (irreversible)')) {
        Enable-ADOptionalFeature -Identity 'Recycle Bin Feature' -Scope ForestOrConfigurationSet -Target $domain.Forest -Confirm:$false
    }
}

Write-Output "Tier model created under OU=CORP,$root. Review with: dsacls `"$($paths['HQ/Users'])`""
