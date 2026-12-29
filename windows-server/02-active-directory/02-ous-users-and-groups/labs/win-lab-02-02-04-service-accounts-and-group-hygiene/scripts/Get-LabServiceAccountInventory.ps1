<#
.SYNOPSIS
    Read-only audit: user accounts with SPNs, managed service accounts, services that log on with domain accounts,
    users with large group tokens, and who may create (d)MSA objects in OUs.

.DESCRIPTION
    Implements Task 1 and the final audit of lab win-lab-02-02-04-service-accounts-and-group-hygiene. Run on DC01
    (or a management host with RSAT AD) as a member of Domain Admins. Nothing is changed.
    Sections (select with -Section, default All):
      Spn       user objects with servicePrincipalName (Kerberoasting candidates) + password age + AES support
      Managed   gMSA/sMSA/dMSA objects and who may retrieve their passwords
      Services  Windows services on -ComputerName that start as CORP\<user> (CIM over WinRM)
      Token     users whose transitive group count exceeds -TokenThreshold (tokenGroups)
      OuAcl     ACEs that grant CreateChild on OUs to non-admin principals (dMSA creation risk)

.PARAMETER ComputerName
    Servers to inspect for service logon accounts. Default SRV01, SRV02.

.PARAMETER TokenThreshold
    Group count above which a user is reported. Default 100.

.EXAMPLE
    .\Get-LabServiceAccountInventory.ps1 -Section Spn, Services | Format-Table -AutoSize

.NOTES
    Lab: win-lab-02-02-04-service-accounts-and-group-hygiene. Validation status: static review - not executed.
#>
[CmdletBinding()]
param(
    [ValidateSet('All', 'Spn', 'Managed', 'Services', 'Token', 'OuAcl')]
    [string[]]$Section = 'All',

    [string[]]$ComputerName = @('SRV01', 'SRV02'),

    [ValidateRange(10, 1000)]
    [int]$TokenThreshold = 100
)

$ErrorActionPreference = 'Stop'
Import-Module ActiveDirectory
$all = $Section -contains 'All'

if ($all -or $Section -contains 'Spn') {
    Get-ADUser -Filter 'servicePrincipalName -like "*"' -Properties servicePrincipalName, PasswordLastSet, 'msDS-SupportedEncryptionTypes', adminCount |
        Where-Object SamAccountName -NE 'krbtgt' | ForEach-Object {
            [pscustomobject]@{
                Section = 'Spn'; Name = $_.SamAccountName; Detail = ($_.servicePrincipalName -join ';')
                PasswordAgeDays = if ($_.PasswordLastSet) { [int]((Get-Date) - $_.PasswordLastSet).TotalDays } else { $null }
                AesOnly = (($_.'msDS-SupportedEncryptionTypes' -band 0x18) -ne 0) -and (($_.'msDS-SupportedEncryptionTypes' -band 0x4) -eq 0)
                Privileged = [bool]$_.adminCount
            }
        }
}

if ($all -or $Section -contains 'Managed') {
    Get-ADServiceAccount -Filter * -Properties PrincipalsAllowedToRetrieveManagedPassword, ObjectClass, servicePrincipalName | ForEach-Object {
        [pscustomobject]@{
            Section = 'Managed'; Name = $_.SamAccountName; Detail = $_.ObjectClass
            PasswordAgeDays = $null; AesOnly = $null
            Privileged = ($_.PrincipalsAllowedToRetrieveManagedPassword -join ';')
        }
    }
}

if ($all -or $Section -contains 'Services') {
    foreach ($c in $ComputerName) {
        Get-CimInstance -ComputerName $c -ClassName Win32_Service -Filter "StartName LIKE 'CORP%' OR StartName LIKE '%@corp.example.com'" -ErrorAction Continue |
            ForEach-Object {
                [pscustomobject]@{ Section = 'Services'; Name = "$c\$($_.Name)"; Detail = $_.StartName; PasswordAgeDays = $null; AesOnly = $null; Privileged = $null }
            }
    }
}

if ($all -or $Section -contains 'Token') {
    Get-ADUser -Filter 'Enabled -eq $true' | ForEach-Object {
        $count = (Get-ADUser -Identity $_ -Properties tokenGroups).tokenGroups.Count
        if ($count -gt $TokenThreshold) {
            [pscustomobject]@{ Section = 'Token'; Name = $_.SamAccountName; Detail = "$count groups"; PasswordAgeDays = $null; AesOnly = $null; Privileged = $null }
        }
    }
}

if ($all -or $Section -contains 'OuAcl') {
    $admins = 'Domain Admins|Enterprise Admins|Administrators|SYSTEM|ENTERPRISE DOMAIN CONTROLLERS|Account Operators'
    Get-ADOrganizationalUnit -Filter * | ForEach-Object {
        $ou = $_.DistinguishedName
        (Get-Acl -Path "AD:$ou").Access |
            Where-Object { $_.AccessControlType -eq 'Allow' -and $_.ActiveDirectoryRights -match 'CreateChild|GenericAll' -and $_.IdentityReference -notmatch $admins } |
            ForEach-Object {
                [pscustomobject]@{ Section = 'OuAcl'; Name = $ou; Detail = "$($_.IdentityReference): $($_.ActiveDirectoryRights) ($($_.ObjectType))"
                    PasswordAgeDays = $null; AesOnly = $null; Privileged = $null }
            }
    }
}
