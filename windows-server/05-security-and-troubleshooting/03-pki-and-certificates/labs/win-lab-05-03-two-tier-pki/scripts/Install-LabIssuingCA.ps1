<#
.SYNOPSIS
    Installs the enterprise issuing CA in two phases (request, then complete).

.DESCRIPTION
    Phase Request:
      - Installs IIS and creates the CertEnroll publication folder and virtual directory
        (with double escaping allowed for delta CRLs).
      - Trusts the root CA (local Root store and AD via certutil -dspublish) and copies the
        root CRL to the publication folder.
      - Writes CAPolicy.inf and installs AD CS as an enterprise subordinate CA, producing a
        certificate request file to be signed by the offline root.
    Phase Complete:
      - Installs the signed CA certificate, sets CRL/delta CRL periods, HTTP CDP/AIA
        extensions, auditing, publishes the CRL and publishes the requested templates.

.PARAMETER Phase
    Request or Complete.

.PARAMETER TransferPath
    Folder with the root certificate/CRL (Request) and the signed .crt (Complete).

.PARAMETER CACommonName
    Common name of the issuing CA.

.PARAMETER PkiHost
    Host name of the HTTP publication point (CNAME to this server).

.PARAMETER Template
    Template names to publish in phase Complete.

.EXAMPLE
    .\Install-LabIssuingCA.ps1 -Phase Request -TransferPath E:\PKI-Transfer -WhatIf

.EXAMPLE
    .\Install-LabIssuingCA.ps1 -Phase Complete -TransferPath E:\PKI-Transfer -Template CorpComputer

.NOTES
    Lab: win-lab-05-03-two-tier-pki. Run on CA-ISS01 as Enterprise Admin.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory)]
    [ValidateSet('Request', 'Complete')]
    [string]$Phase,

    [Parameter(Mandatory)]
    [ValidateScript({ Test-Path -Path $_ -PathType Container })]
    [string]$TransferPath,

    [Parameter()]
    [ValidatePattern('^[A-Za-z0-9 -]{3,64}$')]
    [string]$CACommonName = 'CORP-ISSUING-CA01',

    [Parameter()]
    [ValidatePattern('^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$')]
    [string]$PkiHost = 'pki.corp.example.com',

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string[]]$Template = @('CorpComputer')
)

$publishFolder = 'C:\PKI\CertEnroll'
$requestFile = Join-Path -Path $TransferPath -ChildPath "$env:COMPUTERNAME.req"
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
RenewalValidityPeriodUnits=10
LoadDefaultTemplates=0
AlternateSignatureAlgorithm=0
'@

try {
    if ($Phase -eq 'Request') {
        if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Install IIS and create CertEnroll virtual directory')) {
            Install-WindowsFeature -Name Web-Server, Web-Mgmt-Console -ErrorAction Stop | Out-Null
            New-Item -Path $publishFolder -ItemType Directory -Force | Out-Null
            Import-Module -Name WebAdministration -ErrorAction Stop
            if (-not (Get-WebVirtualDirectory -Site 'Default Web Site' -Name 'CertEnroll')) {
                New-WebVirtualDirectory -Site 'Default Web Site' -Name 'CertEnroll' -PhysicalPath $publishFolder | Out-Null
            }
            Set-WebConfigurationProperty -PSPath 'IIS:\Sites\Default Web Site\CertEnroll' `
                -Filter 'system.webServer/security/requestFiltering' -Name 'allowDoubleEscaping' -Value $true
            Set-WebConfigurationProperty -PSPath 'IIS:\Sites\Default Web Site\CertEnroll' `
                -Filter 'system.webServer/directoryBrowse' -Name 'enabled' -Value $true
        }

        if ($PSCmdlet.ShouldProcess('Root CA certificate', 'Trust locally, publish to AD and copy CRL/CRT to CertEnroll')) {
            foreach ($rootCert in Get-ChildItem -Path $TransferPath -Filter '*.crt') {
                & certutil.exe -addstore -f Root $rootCert.FullName | Out-Null
                & certutil.exe -dspublish -f $rootCert.FullName RootCA | Out-Null
                Copy-Item -Path $rootCert.FullName -Destination $publishFolder -Force
            }
            foreach ($rootCrl in Get-ChildItem -Path $TransferPath -Filter '*.crl') {
                & certutil.exe -addstore -f Root $rootCrl.FullName | Out-Null
                & certutil.exe -dspublish -f $rootCrl.FullName | Out-Null
                Copy-Item -Path $rootCrl.FullName -Destination $publishFolder -Force
            }
        }

        if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, "Install enterprise subordinate CA '$CACommonName' and create request")) {
            Set-Content -Path 'C:\Windows\CAPolicy.inf' -Value $capolicy -Encoding ASCII -ErrorAction Stop
            Install-WindowsFeature -Name ADCS-Cert-Authority -IncludeManagementTools -ErrorAction Stop | Out-Null
            Install-AdcsCertificationAuthority -CAType EnterpriseSubordinateCA -CACommonName $CACommonName `
                -KeyLength 4096 -HashAlgorithmName SHA256 `
                -CryptoProviderName 'RSA#Microsoft Software Key Storage Provider' `
                -OutputCertRequestFile $requestFile -Force -ErrorAction Stop | Out-Null
            Write-Output -InputObject "Request written to $requestFile. Sign it on the root CA, then run -Phase Complete."
        }
    }
    else {
        $signed = Get-ChildItem -Path $TransferPath -Filter "$env:COMPUTERNAME*.crt" | Select-Object -First 1
        if (-not $signed) { throw "No signed certificate matching $env:COMPUTERNAME*.crt in $TransferPath" }

        if ($PSCmdlet.ShouldProcess($CACommonName, "Install CA certificate $($signed.Name) and configure CRL/CDP/AIA")) {
            & certutil.exe -installcert $signed.FullName | Out-Null
            if ($LASTEXITCODE -ne 0) { throw "certutil -installcert failed ($LASTEXITCODE)" }
            Start-Service -Name certsvc -ErrorAction Stop

            $settings = [ordered]@{
                'CA\ValidityPeriodUnits'     = '2'
                'CA\ValidityPeriod'          = 'Years'
                'CA\CRLPeriodUnits'          = '1'
                'CA\CRLPeriod'               = 'Weeks'
                'CA\CRLDeltaPeriodUnits'     = '1'
                'CA\CRLDeltaPeriod'          = 'Days'
                'CA\CRLOverlapPeriodUnits'   = '12'
                'CA\CRLOverlapPeriod'        = 'Hours'
                'CA\AuditFilter'             = '127'
            }
            foreach ($name in $settings.Keys) {
                & certutil.exe -setreg $name $settings[$name] | Out-Null
            }
            & auditpol.exe /set /subcategory:'Certification Services' /success:enable /failure:enable | Out-Null

            Get-CACrlDistributionPoint | Remove-CACrlDistributionPoint -Force
            Add-CACrlDistributionPoint -Uri "$publishFolder\<CAName><CRLNameSuffix><DeltaCRLAllowed>.crl" -PublishToServer -PublishDeltaToServer -Force | Out-Null
            Add-CACrlDistributionPoint -Uri "http://$PkiHost/CertEnroll/<CAName><CRLNameSuffix><DeltaCRLAllowed>.crl" -AddToCertificateCdp -AddToFreshestCrl -Force | Out-Null

            Get-CAAuthorityInformationAccess | Remove-CAAuthorityInformationAccess -Force
            Add-CAAuthorityInformationAccess -Uri "http://$PkiHost/CertEnroll/<ServerDNSName>_<CaName><CertificateName>.crt" -AddToCertificateAia -Force | Out-Null

            Restart-Service -Name certsvc -ErrorAction Stop
            Start-Sleep -Seconds 5
            & certutil.exe -crl | Out-Null
            Copy-Item -Path 'C:\Windows\System32\CertSrv\CertEnroll\*.crt' -Destination $publishFolder -Force
        }

        foreach ($name in $Template) {
            if ($PSCmdlet.ShouldProcess($name, 'Publish certificate template on the CA')) {
                Add-CATemplate -Name $name -Force -ErrorAction Stop
            }
        }
        Get-CATemplate | Select-Object -Property Name, Oid
    }
}
catch {
    Write-Error -Message "Issuing CA phase $Phase failed: $($_.Exception.Message)"
    exit 1
}
