<#
.SYNOPSIS
    Creates a gMSA for a web site and registers its HTTP SPNs safely.

.DESCRIPTION
    Ensures a KDS root key exists, creates (or reuses) a group Managed Service Account that the
    web servers' group may retrieve, restricts it to AES Kerberos encryption and adds the HTTP
    SPNs for the short and fully qualified site names. Before adding an SPN the script checks
    the forest for an existing owner, so duplicates are refused (the same protection as setspn -S).

.PARAMETER AccountName
    gMSA name without the trailing dollar sign (max 15 characters).

.PARAMETER SiteHostName
    Fully qualified host name users type in the browser (must be a DNS A record).

.PARAMETER RetrieverGroup
    Group whose members (computer accounts) may retrieve the gMSA password.

.EXAMPLE
    .\Set-LabServiceAccountSpn.ps1 -AccountName gmsa-web -SiteHostName web.corp.example.com -RetrieverGroup GG-WebServers -WhatIf

.NOTES
    Lab: win-lab-05-02-kerberos-spn-and-delegation. Run on DC01 as Domain Admin.
    Add-KdsRootKey -EffectiveTime backdated is acceptable ONLY in an isolated lab.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^[A-Za-z0-9-]{1,15}$')]
    [string]$AccountName,

    [Parameter(Mandatory)]
    [ValidatePattern('^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$')]
    [string]$SiteHostName,

    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string]$RetrieverGroup
)

try {
    Import-Module -Name ActiveDirectory -ErrorAction Stop

    if (-not (Get-KdsRootKey)) {
        if ($PSCmdlet.ShouldProcess('Forest', 'Add KDS root key (lab: effective 10 hours in the past)')) {
            Add-KdsRootKey -EffectiveTime ((Get-Date).AddHours(-10)) | Out-Null
        }
    }

    $account = Get-ADServiceAccount -Filter "Name -eq '$AccountName'"
    if (-not $account) {
        if ($PSCmdlet.ShouldProcess($AccountName, 'Create gMSA')) {
            New-ADServiceAccount -Name $AccountName -DNSHostName "$AccountName.$((Get-ADDomain).DNSRoot)" `
                -PrincipalsAllowedToRetrieveManagedPassword $RetrieverGroup -KerberosEncryptionType AES128, AES256 -ErrorAction Stop
        }
    }

    $shortName = $SiteHostName.Split('.')[0]
    foreach ($spn in @("HTTP/$SiteHostName", "HTTP/$shortName")) {
        $owner = Get-ADObject -LDAPFilter "(servicePrincipalName=$spn)" -Properties servicePrincipalName
        if ($owner -and $owner.Name -ne $AccountName) {
            Write-Warning -Message "SPN $spn is already registered on $($owner.DistinguishedName); not adding a duplicate."
            continue
        }
        if (-not $owner -and $PSCmdlet.ShouldProcess($AccountName, "Add SPN $spn")) {
            Set-ADServiceAccount -Identity $AccountName -ServicePrincipalNames @{ Add = $spn } -ErrorAction Stop
        }
    }

    Get-ADServiceAccount -Identity $AccountName -Properties ServicePrincipalNames, msDS-SupportedEncryptionTypes |
        Select-Object -Property Name, ServicePrincipalNames, msDS-SupportedEncryptionTypes
}
catch {
    Write-Error -Message "Service account configuration failed: $($_.Exception.Message)"
    exit 1
}
