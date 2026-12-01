<#
.SYNOPSIS
    Creates the KDS root key (if needed) and a gMSA for the lab web server.

.DESCRIPTION
    Implements Task 5 of lab win-lab-02-02-ou-delegation-gmsa. Run on DC01 as a Domain Admin.
      1. Ensures a KDS root key exists. With -LabBackdateKdsKey the key's effective time
         is set 10 hours in the past so it can be used immediately - acceptable ONLY in
         an isolated single-site lab; production must use -EffectiveImmediately and
         wait for replication (10 h).
      2. Adds the web server's computer account to GG-WebServers.
      3. Creates gMSA gmsaWeb (DNSHostName gmsaWeb.corp.example.com) in
         OU=ServiceAccounts with PrincipalsAllowedToRetrieveManagedPassword = GG-WebServers.
    Afterwards, on the web server: klist purge -li 0x3e7 (or reboot),
    Install-ADServiceAccount gmsaWeb; Test-ADServiceAccount gmsaWeb.

.PARAMETER Name
    gMSA name (sAMAccountName becomes <Name>$).

.PARAMETER WebServer
    Computer account allowed to use the gMSA.

.PARAMETER AllowedGroup
    Group holding the allowed computers.

.PARAMETER Path
    OU for the gMSA object.

.PARAMETER LabBackdateKdsKey
    Create the KDS root key backdated by 10 hours (isolated lab only).

.EXAMPLE
    .\New-LabGroupManagedServiceAccount.ps1 -WhatIf

.EXAMPLE
    .\New-LabGroupManagedServiceAccount.ps1 -WebServer SRV01 -LabBackdateKdsKey

.NOTES
    Lab: win-lab-02-02-ou-delegation-gmsa. Validation status: static review.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidatePattern('^[A-Za-z0-9-]{1,15}$')]
    [string]$Name = 'gmsaWeb',

    [ValidatePattern('^[A-Za-z0-9-]{1,15}$')]
    [string]$WebServer = 'SRV01',

    [ValidateNotNullOrEmpty()]
    [string]$AllowedGroup = 'GG-WebServers',

    [ValidatePattern('^OU=.+,DC=.+$')]
    [string]$Path = 'OU=ServiceAccounts,OU=Corp,DC=corp,DC=example,DC=com',

    [switch]$LabBackdateKdsKey
)

#Requires -Modules ActiveDirectory
$ErrorActionPreference = 'Stop'

$key = Get-KdsRootKey | Sort-Object EffectiveTime | Select-Object -First 1
if (-not $key) {
    if ($LabBackdateKdsKey) {
        if ($PSCmdlet.ShouldProcess('Forest', 'Add-KdsRootKey backdated 10 h (LAB ONLY)')) {
            Add-KdsRootKey -EffectiveTime ((Get-Date).AddHours(-10)) | Out-Null
        }
    }
    elseif ($PSCmdlet.ShouldProcess('Forest', 'Add-KdsRootKey -EffectiveImmediately (usable after ~10 h)')) {
        Add-KdsRootKey -EffectiveImmediately | Out-Null
        Write-Warning 'KDS root key created; gMSA password retrieval works once the key is effective on all DCs (10 h).'
    }
}
elseif ($key.EffectiveTime -gt (Get-Date)) {
    Write-Warning "KDS root key becomes effective at $($key.EffectiveTime)."
}

$computer = Get-ADComputer -Identity $WebServer
$members = Get-ADGroupMember -Identity $AllowedGroup | Select-Object -ExpandProperty DistinguishedName
if ($members -notcontains $computer.DistinguishedName -and
    $PSCmdlet.ShouldProcess($AllowedGroup, "Add computer $WebServer")) {
    Add-ADGroupMember -Identity $AllowedGroup -Members $computer
}

if (-not (Get-ADServiceAccount -Filter "Name -eq '$Name'")) {
    if ($PSCmdlet.ShouldProcess($Name, "New-ADServiceAccount (gMSA) allowed for $AllowedGroup")) {
        New-ADServiceAccount -Name $Name -DNSHostName "$Name.corp.example.com" -Path $Path `
            -PrincipalsAllowedToRetrieveManagedPassword $AllowedGroup -ManagedPasswordIntervalInDays 30 `
            -KerberosEncryptionType AES128, AES256 -Description "gMSA for IIS app pool on $WebServer"
    }
}

Get-ADServiceAccount -Identity $Name -Properties PrincipalsAllowedToRetrieveManagedPassword, msDS-ManagedPasswordInterval -ErrorAction SilentlyContinue |
    Select-Object Name, SamAccountName, DNSHostName, msDS-ManagedPasswordInterval, PrincipalsAllowedToRetrieveManagedPassword
