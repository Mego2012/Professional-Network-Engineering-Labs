<#
.SYNOPSIS
    Security+ lab 03-03: create a group Managed Service Account (gMSA) for the reporting service and run the
    service under it instead of a user account with a static password.
.NOTES
    Run on DC01 (domain corp.example.com) as a Domain Admin, lab only. Requires the ActiveDirectory module.
#>
[CmdletBinding()]
param(
    [string]$GmsaName   = 'gmsa-report',
    [string]$HostGroup  = 'GG-gMSA-Report-Hosts',
    [string[]]$Hosts    = @('SRV-APP01$', 'SRV-APP02$'),
    [string]$DnsHost    = 'report.corp.example.com'
)
Import-Module ActiveDirectory

# 1. KDS root key (once per forest). In a LAB, backdate 10 h so the key is usable at once; in production wait 10 h.
if (-not (Get-KdsRootKey)) {
    Add-KdsRootKey -EffectiveTime ((Get-Date).AddHours(-10)) | Out-Null
}

# 2. Only computers in this group may retrieve the gMSA password (least privilege for the secret itself)
if (-not (Get-ADGroup -Filter "Name -eq '$HostGroup'")) {
    New-ADGroup -Name $HostGroup -GroupScope Global -GroupCategory Security -Path 'OU=Groups,OU=Corp,DC=corp,DC=example,DC=com'
}
Add-ADGroupMember -Identity $HostGroup -Members $Hosts

# 3. The gMSA: 240-character random password, rotated by AD every 30 days, never known to a human
New-ADServiceAccount -Name $GmsaName -DNSHostName $DnsHost `
    -PrincipalsAllowedToRetrieveManagedPassword $HostGroup `
    -ManagedPasswordIntervalInDays 30 `
    -KerberosEncryptionType AES128, AES256

Get-ADServiceAccount $GmsaName -Properties PrincipalsAllowedToRetrieveManagedPassword, msDS-ManagedPasswordInterval |
    Select-Object Name, DNSHostName, PrincipalsAllowedToRetrieveManagedPassword, msDS-ManagedPasswordInterval
