<#
.SYNOPSIS
    Migrates the lab services away from user-based service accounts: the IIS farm to a gMSA, ReportSvc to a dMSA.

.DESCRIPTION
    Lab win-lab-02-02-04-service-accounts-and-group-hygiene, Tasks 3-5. Run as Domain Admin.
      -Mode Gmsa (run on DC01):
          checks the KDS root key is effective, creates GG-gMSA-WebHosts (SRV01$, SRV02$), creates gmsa-web with
          SPN HTTP/web.corp.example.com after removing that SPN from svc-weblegacy.
      -Mode GmsaHost (run on SRV01 and SRV02):
          purges the computer's Kerberos tickets (new group membership), installs and tests gmsa-web, switches
          DefaultAppPool to CORP\gmsa-web$ with no password.
      -Mode DmsaStart / -Mode DmsaComplete (run on DC01):
          creates dmsa-report (-CreateDelegatedServiceAccount) and starts or completes the migration from svc-report.
          On SRV01 the registry value DelegatedMSAEnabled=1 must exist (Task 5) and ReportSvc must be restarted
          between Start and Complete so the host learns the new identity.
    Supports -WhatIf. No passwords are handled: managed accounts have none.

.PARAMETER Mode
    Gmsa, GmsaHost, DmsaStart or DmsaComplete.

.EXAMPLE
    .\Invoke-LabServiceAccountMigration.ps1 -Mode Gmsa -WhatIf

.NOTES
    Lab: win-lab-02-02-04-service-accounts-and-group-hygiene. Validation status: static review - not executed.
    dMSA cmdlets/parameters follow current Microsoft documentation for Windows Server 2025; confirm on Learn before use.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateSet('Gmsa', 'GmsaHost', 'DmsaStart', 'DmsaComplete')]
    [string]$Mode
)

$ErrorActionPreference = 'Stop'
Import-Module ActiveDirectory
$domainDn = (Get-ADDomain).DistinguishedName
$svcOu = "OU=Service Accounts,$domainDn"

switch ($Mode) {
    'Gmsa' {
        $key = Get-KdsRootKey | Sort-Object EffectiveTime | Select-Object -First 1
        if (-not $key) { throw 'No KDS root key. Production: Add-KdsRootKey (wait 10 h). Lab: see Fault F1.' }
        if ($key.EffectiveTime -gt (Get-Date)) { throw "KDS root key not effective until $($key.EffectiveTime) - see Fault F1." }

        if ($PSCmdlet.ShouldProcess('GG-gMSA-WebHosts', 'Create group with SRV01$ and SRV02$')) {
            if (-not (Get-ADGroup -Filter "Name -eq 'GG-gMSA-WebHosts'")) {
                New-ADGroup -Name 'GG-gMSA-WebHosts' -GroupScope Global -Path $svcOu -Description 'Hosts allowed to retrieve gmsa-web'
            }
            Add-ADGroupMember -Identity 'GG-gMSA-WebHosts' -Members (Get-ADComputer SRV01), (Get-ADComputer SRV02)
        }
        $spn = 'HTTP/web.corp.example.com'
        $holder = Get-ADObject -LDAPFilter "(servicePrincipalName=$spn)"
        if ($holder -and $holder.Name -ne 'gmsa-web' -and $PSCmdlet.ShouldProcess($holder.DistinguishedName, "Remove SPN $spn")) {
            Set-ADObject -Identity $holder -Remove @{ servicePrincipalName = $spn }
        }
        if ($PSCmdlet.ShouldProcess('gmsa-web', 'New-ADServiceAccount (gMSA)')) {
            New-ADServiceAccount -Name 'gmsa-web' -DNSHostName 'gmsa-web.corp.example.com' -Path $svcOu `
                -PrincipalsAllowedToRetrieveManagedPassword 'GG-gMSA-WebHosts' -ServicePrincipalNames $spn `
                -KerberosEncryptionType AES128, AES256
        }
    }
    'GmsaHost' {
        if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Purge computer tickets, install gmsa-web, switch DefaultAppPool')) {
            & klist.exe purge -li 0x3e7 | Out-Null          # refresh the computer's group membership
            $null = Install-WindowsFeature RSAT-AD-PowerShell
            Install-ADServiceAccount -Identity 'gmsa-web'
            if (-not (Test-ADServiceAccount -Identity 'gmsa-web')) { throw 'Test-ADServiceAccount failed - see Fault F2.' }
            Import-Module WebAdministration
            Set-ItemProperty 'IIS:\AppPools\DefaultAppPool' -Name processModel -Value @{ userName = 'CORP\gmsa-web$'; password = ''; identityType = 3 }
            Restart-WebAppPool -Name DefaultAppPool
        }
    }
    'DmsaStart' {
        $old = Get-ADUser -Identity 'svc-report'
        if ($PSCmdlet.ShouldProcess('dmsa-report', "Create dMSA and start migration from $($old.DistinguishedName)")) {
            if (-not (Get-ADServiceAccount -Filter "Name -eq 'dmsa-report'")) {
                New-ADServiceAccount -Name 'dmsa-report' -DNSHostName 'dmsa-report.corp.example.com' -Path $svcOu `
                    -CreateDelegatedServiceAccount -KerberosEncryptionType AES256
            }
            Start-ADServiceAccountMigration -Identity 'dmsa-report' -SupersededAccount $old.DistinguishedName
        }
    }
    'DmsaComplete' {
        $old = Get-ADUser -Identity 'svc-report'
        if ($PSCmdlet.ShouldProcess('dmsa-report', 'Complete migration (svc-report password no longer used)')) {
            Complete-ADServiceAccountMigration -Identity 'dmsa-report' -SupersededAccount $old.DistinguishedName
        }
    }
}
