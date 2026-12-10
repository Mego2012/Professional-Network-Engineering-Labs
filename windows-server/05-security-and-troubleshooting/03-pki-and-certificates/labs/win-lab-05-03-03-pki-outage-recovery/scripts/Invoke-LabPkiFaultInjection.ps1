<#
.SYNOPSIS
    Instructor script: injects the PKI outage faults of Lab 05-03-03.

.DESCRIPTION
    Faults (choose with -Fault):
      ShortCrl   (CA-ISS01) sets the base CRL period to 1 hour with no overlap and disables delta
                 CRLs, publishes a CRL and then STOPS and disables the CA service, so the published
                 CRL expires about an hour later ("CA down over the weekend").
      BrokenAia  (CA-ISS01) moves the issuing CA certificate out of the CertEnroll folder, so the
                 AIA URL returns 404 for clients that do not already cache the certificate.
      HoldSubCa  (CA-ROOT01) revokes the issuing CA certificate with reason 6 (Certificate Hold)
                 and publishes a new root CRL to the transfer folder. The instructor then copies
                 the CRL to http://pki.corp.example.com/CertEnroll/ as the "routine" root CRL refresh.
    The script must run on the computer that owns each fault. Original settings are written to
    C:\LabPkiFault\original-settings.txt. Run only after checkpointing all PKI VMs.
    Supports -WhatIf and -Confirm.

.PARAMETER Fault
    ShortCrl, BrokenAia or HoldSubCa.

.PARAMETER SubCaCommonName
    Common name of the issuing CA (for HoldSubCa). Default: CORP-ISSUING-CA01.

.PARAMETER TransferPath
    Folder that receives the new root CRL (for HoldSubCa). Default: E:\PKI-Transfer.

.EXAMPLE
    .\Invoke-LabPkiFaultInjection.ps1 -Fault ShortCrl, BrokenAia -WhatIf

.EXAMPLE
    .\Invoke-LabPkiFaultInjection.ps1 -Fault HoldSubCa

.NOTES
    Lab: win-lab-05-03-03-pki-outage-recovery. Run elevated on CA-ISS01 (ShortCrl, BrokenAia) and on
    CA-ROOT01 (HoldSubCa). Inject ShortCrl at least 90 minutes before learners start.
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory)]
    [ValidateSet('ShortCrl', 'BrokenAia', 'HoldSubCa')]
    [string[]]$Fault,

    [Parameter()]
    [ValidatePattern('^[A-Za-z0-9 _-]+$')]
    [string]$SubCaCommonName = 'CORP-ISSUING-CA01',

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$TransferPath = 'E:\PKI-Transfer'
)

$log = 'C:\LabPkiFault\original-settings.txt'
function Save-Original {
    param([string]$Line)
    New-Item -Path (Split-Path -Path $log -Parent) -ItemType Directory -Force | Out-Null
    Add-Content -Path $log -Value ("{0:s} {1}" -f (Get-Date), $Line)
}

try {
    if ($Fault -contains 'ShortCrl' -and $PSCmdlet.ShouldProcess($env:COMPUTERNAME, '1-hour CRL, no delta, publish, stop CertSvc')) {
        foreach ($name in 'CRLPeriodUnits', 'CRLPeriod', 'CRLOverlapUnits', 'CRLOverlapPeriod', 'CRLDeltaPeriodUnits') {
            Save-Original -Line ("{0} = {1}" -f $name, ((& certutil.exe -getreg "CA\$name") -match '=' | Select-Object -First 1))
        }
        & certutil.exe -setreg CA\CRLPeriodUnits 1 | Out-Null
        & certutil.exe -setreg CA\CRLPeriod Hours | Out-Null
        & certutil.exe -setreg CA\CRLOverlapUnits 0 | Out-Null
        & certutil.exe -setreg CA\CRLDeltaPeriodUnits 0 | Out-Null
        Restart-Service -Name CertSvc -ErrorAction Stop
        & certutil.exe -crl | Out-Null
        Stop-Service -Name CertSvc -ErrorAction Stop
        Set-Service -Name CertSvc -StartupType Disabled
    }

    if ($Fault -contains 'BrokenAia') {
        $folder = 'C:\Windows\System32\CertSrv\CertEnroll'
        $crt = Get-ChildItem -Path $folder -Filter "*_$SubCaCommonName*.crt" -ErrorAction Stop
        foreach ($file in $crt) {
            if ($PSCmdlet.ShouldProcess($file.FullName, 'Move AIA certificate to C:\LabPkiFault')) {
                Save-Original -Line "AIA file $($file.Name) moved from $folder"
                New-Item -Path C:\LabPkiFault -ItemType Directory -Force | Out-Null
                Move-Item -Path $file.FullName -Destination C:\LabPkiFault -Force
            }
        }
    }

    if ($Fault -contains 'HoldSubCa') {
        $rows = & certutil.exe -view -restrict 'Disposition=20' -out 'SerialNumber,CommonName' csv | ConvertFrom-Csv
        $sub = $rows | Where-Object { $_.'Issued Common Name' -eq $SubCaCommonName } | Select-Object -Last 1
        if (-not $sub) { throw "No issued certificate for $SubCaCommonName found in this CA database (run on CA-ROOT01)." }
        $serial = $sub.'Serial Number'
        if ($PSCmdlet.ShouldProcess("$SubCaCommonName serial $serial", 'Revoke with reason 6 (Certificate Hold) and publish root CRL')) {
            Save-Original -Line "HoldSubCa serial $serial (undo: certutil -revoke $serial unrevoke)"
            & certutil.exe -revoke $serial 6 | Out-Null
            & certutil.exe -crl | Out-Null
            Copy-Item -Path 'C:\Windows\System32\CertSrv\CertEnroll\*.crl' -Destination $TransferPath -Force
        }
    }
    Write-Warning -Message "Injected: $($Fault -join ', '). Originals logged in $log."
}
catch {
    Write-Error -Message "PKI fault injection failed: $($_.Exception.Message)"
    exit 1
}
