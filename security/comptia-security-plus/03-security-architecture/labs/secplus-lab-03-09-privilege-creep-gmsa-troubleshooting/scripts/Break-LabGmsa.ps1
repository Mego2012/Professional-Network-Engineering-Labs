<#
.SYNOPSIS
    Security+ lab 03-09 (instructor): inject four gMSA faults into the lab domain after lab 03-03 was completed.
    Run on DC01 / SRV-APP02 as indicated. Students troubleshoot without reading this file.
#>
param([ValidateSet('DC01', 'SRV-APP02')][string]$On = 'DC01')
if ($On -eq 'DC01') {
    # Fault 1: SRV-APP02 uses the gMSA but is not allowed to retrieve its password
    Remove-ADGroupMember 'GG-gMSA-Report-Hosts' -Members 'SRV-APP02$' -Confirm:$false
    # Fault 2: only AES is allowed for the gMSA, but the legacy app server is configured for RC4 only (see SRV-APP02 part)
    Set-ADServiceAccount gmsa-report -KerberosEncryptionType AES256
    # Fault 3: the SPN for the web service is still registered on the old user account -> duplicate SPN
    Set-ADServiceAccount gmsa-report -ServicePrincipalNames @{Add = 'HTTP/report.corp.example.com'}
}
else {
    # Fault 4: service configured with the account name without the trailing '$'
    sc.exe config ReportSvc obj= 'CORP\gmsa-report' | Out-Null
    # (part of fault 2) restrict Kerberos to RC4 on this host through the registry used by the
    # "Network security: Configure encryption types allowed for Kerberos" policy
    New-Item 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System\Kerberos\Parameters' -Force | Out-Null
    Set-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System\Kerberos\Parameters' SupportedEncryptionTypes 4
}
