<#
.SYNOPSIS
    Installs AD CS on SRV-PKI01 as the enterprise issuing CA and enables certificate
    autoenrollment for 802.1X EAP-TLS (project 10-complete-enterprise-infrastructure).

.DESCRIPTION
    -Phase Install
        Installs ADCS-Cert-Authority and ADCS-Web-Enrollment, then configures the CA with
        Install-AdcsCertificationAuthority as -CAType EnterpriseRootCa (lab) or
        EnterpriseSubordinateCa (production, with an offline root - the request file is
        written to C:\PKI and must be signed by the offline root, then installed with
        certutil -installcert). RSA 4096 / SHA256 / 5-year validity for a root.
        Publishes CRL and AIA to http://pki.corp.example.com/pki/ (a DNS CNAME to
        SRV-PKI01) in addition to LDAP, sets CRL period 1 week / overlap 2 days.
    -Phase Templates
        Publishes the certificate templates the network needs (they must first be
        duplicated in certtmpl.msc as described in README section 7 - there is no
        built-in cmdlet that duplicates templates):
            CORP-Workstation-8021X  (from Workstation Authentication, autoenroll Domain Computers)
            CORP-NPS-Server         (from RAS and IAS Server, autoenroll RAS and IAS Servers)
        and creates GPO CORP-PKI-Autoenrollment linked to the domain root
        (AEPolicy = 7: enroll, renew, update templates).
    -Phase BackupKey
        Backs up the CA database and private key to -BackupPath; the PFX password is read
        with Read-Host -AsSecureString. Move the backup offline immediately.

    Static review only - not executed on an emulator.

.EXAMPLE
    .\Install-EnterpriseCa.ps1 -Phase Install -WhatIf

.EXAMPLE
    .\Install-EnterpriseCa.ps1 -Phase Templates -Verbose
#>
#Requires -Version 5.1
#Requires -RunAsAdministrator
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('Install', 'Templates', 'BackupKey')]
    [string]$Phase,

    [ValidateSet('EnterpriseRootCa', 'EnterpriseSubordinateCa')]
    [string]$CAType = 'EnterpriseRootCa',

    [ValidateNotNullOrEmpty()][string]$CACommonName = 'CORP-Issuing-CA01',
    [ValidateNotNullOrEmpty()][string]$PkiHttpBase = 'http://pki.corp.example.com/pki',
    [ValidateNotNullOrEmpty()][string[]]$Template = @('CORP-Workstation-8021X', 'CORP-NPS-Server'),
    [ValidateNotNullOrEmpty()][string]$DomainDn = 'DC=corp,DC=example,DC=com',
    [ValidateNotNullOrEmpty()][string]$BackupPath = 'C:\PKI\Backup'
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

switch ($Phase) {
    'Install' {
        if ($PSCmdlet.ShouldProcess('ADCS-Cert-Authority, ADCS-Web-Enrollment', 'Install Windows features')) {
            Install-WindowsFeature -Name ADCS-Cert-Authority, ADCS-Web-Enrollment -IncludeManagementTools | Out-Null
        }
        Import-Module ADCSDeployment
        $common = @{
            CAType              = $CAType
            CACommonName        = $CACommonName
            CADistinguishedNameSuffix = 'O=CORP,C=US'
            CryptoProviderName  = 'RSA#Microsoft Software Key Storage Provider'
            KeyLength           = 4096
            HashAlgorithmName   = 'SHA256'
            DatabaseDirectory   = 'C:\Windows\System32\CertLog'
            Force               = $true
        }
        if ($CAType -eq 'EnterpriseRootCa') {
            $common.ValidityPeriod = 'Years'
            $common.ValidityPeriodUnits = 5
        }
        else {
            New-Item -Path 'C:\PKI' -ItemType Directory -Force | Out-Null
            $common.OutputCertRequestFile = "C:\PKI\$CACommonName.req"
        }
        if ($PSCmdlet.ShouldProcess($CACommonName, "Configure $CAType")) {
            Install-AdcsCertificationAuthority @common | Out-Null
        }

        if ($PSCmdlet.ShouldProcess($CACommonName, "Add HTTP CDP/AIA at $PkiHttpBase, CRL 1 week / overlap 2 days")) {
            Add-CACrlDistributionPoint -Uri "$PkiHttpBase/<CaName><CRLNameSuffix><DeltaCRLAllowed>.crl" `
                -AddToCertificateCdp -AddToFreshestCrl -Force | Out-Null
            Add-CAAuthorityInformationAccess -Uri "$PkiHttpBase/<ServerDNSName>_<CaName><CertificateName>.crt" `
                -AddToCertificateAia -Force | Out-Null
            & certutil.exe -setreg CA\CRLPeriodUnits 1 | Out-Null
            & certutil.exe -setreg CA\CRLPeriod 'Weeks' | Out-Null
            & certutil.exe -setreg CA\CRLOverlapUnits 2 | Out-Null
            & certutil.exe -setreg CA\CRLOverlapPeriod 'Days' | Out-Null
            & certutil.exe -setreg CA\AuditFilter 127 | Out-Null
            Restart-Service -Name CertSvc
            & certutil.exe -crl | Out-Null
        }
        if ($PSCmdlet.ShouldProcess('IIS', 'Publish C:\Windows\System32\CertSrv\CertEnroll as virtual directory /pki')) {
            Import-Module WebAdministration
            if (-not (Get-WebVirtualDirectory -Site 'Default Web Site' -Name 'pki' -ErrorAction SilentlyContinue)) {
                New-WebVirtualDirectory -Site 'Default Web Site' -Name 'pki' -PhysicalPath 'C:\Windows\System32\CertSrv\CertEnroll' | Out-Null
            }
            # Delta CRL names contain '+', which IIS request filtering rejects by default
            Set-WebConfigurationProperty -PSPath 'IIS:\Sites\Default Web Site\pki' -Filter 'system.webServer/security/requestFiltering' `
                -Name 'allowDoubleEscaping' -Value $true
        }
        if ($CAType -eq 'EnterpriseSubordinateCa') {
            Write-Warning "Sign C:\PKI\$CACommonName.req on the offline root, then: certutil -installcert <issued.crt> ; Start-Service CertSvc"
        }
    }
    'Templates' {
        Import-Module ADCSAdministration
        foreach ($t in $Template) {
            $published = Get-CATemplate | Where-Object { $_.Name -eq $t }
            if (-not $published -and $PSCmdlet.ShouldProcess($t, 'Publish certificate template on the CA')) {
                Add-CATemplate -Name $t -Force
            }
        }
        Import-Module GroupPolicy
        $gpo = 'CORP-PKI-Autoenrollment'
        if (-not (Get-GPO -Name $gpo -ErrorAction SilentlyContinue) -and $PSCmdlet.ShouldProcess($gpo, 'Create GPO')) {
            New-GPO -Name $gpo -Comment 'Computer and user certificate autoenrollment - project 10' | Out-Null
        }
        if ($PSCmdlet.ShouldProcess($gpo, 'AEPolicy = 7 for computers and users')) {
            Set-GPRegistryValue -Name $gpo -Key 'HKLM\SOFTWARE\Policies\Microsoft\Cryptography\AutoEnrollment' -ValueName 'AEPolicy' -Type DWord -Value 7 | Out-Null
            Set-GPRegistryValue -Name $gpo -Key 'HKCU\SOFTWARE\Policies\Microsoft\Cryptography\AutoEnrollment' -ValueName 'AEPolicy' -Type DWord -Value 7 | Out-Null
        }
        $linked = (Get-GPInheritance -Target $DomainDn).GpoLinks | Where-Object { $_.DisplayName -eq $gpo }
        if (-not $linked -and $PSCmdlet.ShouldProcess($DomainDn, "Link $gpo")) {
            New-GPLink -Name $gpo -Target $DomainDn -LinkEnabled Yes | Out-Null
        }
    }
    'BackupKey' {
        $pfxPassword = Read-Host -Prompt 'Password to protect the CA key backup' -AsSecureString
        if ($PSCmdlet.ShouldProcess($BackupPath, 'Back up CA database and private key')) {
            New-Item -Path $BackupPath -ItemType Directory -Force | Out-Null
            Import-Module ADCSAdministration
            Backup-CARoleService -Path $BackupPath -Password $pfxPassword
            Write-Warning "Move $BackupPath to offline storage now and delete the local copy."
        }
    }
}
