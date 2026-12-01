<#
.SYNOPSIS
    Installs and configures the offline standalone root CA (CORP-ROOT-CA).

.DESCRIPTION
    Writes C:\Windows\CAPolicy.inf, installs the AD CS role as a standalone root CA (RSA 4096,
    SHA-256, 20 years), sets the validity of issued (subordinate) certificates to 10 years,
    a 26-week CRL period, HTTP-only CDP/AIA extensions pointing at pki.corp.example.com,
    enables full CA auditing, publishes the first CRL and copies the root certificate and CRL
    to an export folder for transfer to the issuing CA.

.PARAMETER CACommonName
    Common name of the root CA.

.PARAMETER PkiHost
    Host name of the HTTP publication point.

.PARAMETER ConfigurationDN
    AD configuration partition DN (lets the offline CA write correct LDAP-free metadata).

.PARAMETER ExportPath
    Folder that receives the root certificate and CRL.

.EXAMPLE
    .\Install-LabRootCA.ps1 -WhatIf

.EXAMPLE
    .\Install-LabRootCA.ps1 -ExportPath E:\PKI-Transfer -Verbose

.NOTES
    Lab: win-lab-05-03-two-tier-pki. Run elevated on CA-ROOT01 (workgroup). The CA key is
    created in the software KSP; production roots should use an HSM.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [Parameter()]
    [ValidatePattern('^[A-Za-z0-9 -]{3,64}$')]
    [string]$CACommonName = 'CORP-ROOT-CA',

    [Parameter()]
    [ValidatePattern('^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$')]
    [string]$PkiHost = 'pki.corp.example.com',

    [Parameter()]
    [ValidatePattern('^CN=Configuration,DC=.+$')]
    [string]$ConfigurationDN = 'CN=Configuration,DC=corp,DC=example,DC=com',

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$ExportPath = 'C:\PKI-Transfer'
)

$capolicy = @'
[Version]
Signature="$Windows NT$"

[PolicyStatementExtension]
Policies=InternalPolicy

[InternalPolicy]
OID=1.2.3.4.1455.67.89.5
Notice="Internal corp.example.com PKI - lab use only"
URL=http://pki.corp.example.com/cps.html

[Certsrv_Server]
RenewalKeyLength=4096
RenewalValidityPeriod=Years
RenewalValidityPeriodUnits=20
CRLPeriod=Weeks
CRLPeriodUnits=26
CRLDeltaPeriodUnits=0
LoadDefaultTemplates=0
AlternateSignatureAlgorithm=0
'@

$certEnroll = 'C:\Windows\System32\CertSrv\CertEnroll'

try {
    if ($PSCmdlet.ShouldProcess('C:\Windows\CAPolicy.inf', 'Write CAPolicy.inf')) {
        Set-Content -Path 'C:\Windows\CAPolicy.inf' -Value $capolicy -Encoding ASCII -ErrorAction Stop
    }

    if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, "Install standalone root CA '$CACommonName'")) {
        Install-WindowsFeature -Name ADCS-Cert-Authority -IncludeManagementTools -ErrorAction Stop | Out-Null
        Install-AdcsCertificationAuthority -CAType StandaloneRootCA -CACommonName $CACommonName `
            -KeyLength 4096 -HashAlgorithmName SHA256 `
            -CryptoProviderName 'RSA#Microsoft Software Key Storage Provider' `
            -ValidityPeriod Years -ValidityPeriodUnits 20 -Force -ErrorAction Stop | Out-Null
    }

    if ($PSCmdlet.ShouldProcess($CACommonName, 'Configure validity, CRL period, auditing, CDP and AIA')) {
        $settings = [ordered]@{
            'CA\DSConfigDN'             = $ConfigurationDN
            'CA\ValidityPeriodUnits'    = '10'
            'CA\ValidityPeriod'         = 'Years'
            'CA\CRLPeriodUnits'         = '26'
            'CA\CRLPeriod'              = 'Weeks'
            'CA\CRLOverlapPeriodUnits'  = '2'
            'CA\CRLOverlapPeriod'       = 'Weeks'
            'CA\CRLDeltaPeriodUnits'    = '0'
            'CA\AuditFilter'            = '127'
        }
        foreach ($name in $settings.Keys) {
            & certutil.exe -setreg $name $settings[$name] | Out-Null
            if ($LASTEXITCODE -ne 0) { throw "certutil -setreg $name failed ($LASTEXITCODE)" }
        }
        & auditpol.exe /set /subcategory:'Certification Services' /success:enable /failure:enable | Out-Null

        Get-CACrlDistributionPoint | Remove-CACrlDistributionPoint -Force
        Add-CACrlDistributionPoint -Uri "$certEnroll\<CAName><CRLNameSuffix><DeltaCRLAllowed>.crl" -PublishToServer -Force | Out-Null
        Add-CACrlDistributionPoint -Uri "http://$PkiHost/CertEnroll/<CAName><CRLNameSuffix><DeltaCRLAllowed>.crl" -AddToCertificateCdp -Force | Out-Null

        Get-CAAuthorityInformationAccess | Remove-CAAuthorityInformationAccess -Force
        Add-CAAuthorityInformationAccess -Uri "http://$PkiHost/CertEnroll/<ServerDNSName>_<CaName><CertificateName>.crt" -AddToCertificateAia -Force | Out-Null

        Restart-Service -Name certsvc -ErrorAction Stop
        Start-Sleep -Seconds 5
        & certutil.exe -crl | Out-Null
    }

    if ($PSCmdlet.ShouldProcess($ExportPath, 'Copy root certificate and CRL for transfer')) {
        New-Item -Path $ExportPath -ItemType Directory -Force | Out-Null
        Copy-Item -Path "$certEnroll\*.crt", "$certEnroll\*.crl" -Destination $ExportPath -Force -ErrorAction Stop
        Get-ChildItem -Path $ExportPath | Select-Object -Property Name, Length, LastWriteTime
    }
}
catch {
    Write-Error -Message "Root CA setup failed: $($_.Exception.Message)"
    exit 1
}
