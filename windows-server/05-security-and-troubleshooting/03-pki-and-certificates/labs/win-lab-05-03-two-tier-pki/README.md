# Lab 05-03 — Two-Tier AD CS Hierarchy with HTTP CDP/AIA, Templates and Auto-Enrollment

| Item | Value |
|---|---|
| Lab ID | `win-lab-05-03-two-tier-pki` |
| Track / Module | Windows Server — [05-03 PKI and Certificates](../../README.md) |
| Level | 1 Fundamentals |
| Difficulty | Advanced |
| Estimated time | 180 minutes |
| Platforms | GNS3 (via tools/gns3_lab.py), Hyper-V, VMware Workstation, VirtualBox |
| Requirements | Windows Server 2025/2022 evaluation (180 days); not CML-Free compatible |
| Exam mapping | AZ-802 — certificates for Windows Server workloads (modern); 70-742 AD CS (legacy MCSA) |
| Validation status | Static review — scripts and steps not executed in a live lab |

## 1. Objective

- Build an offline standalone root CA with a `CAPolicy.inf` and long CRL period.
- Build an enterprise subordinate (issuing) CA whose certificate is signed by the offline root.
- Publish CA certificates and CRLs over HTTP (`pki.corp.example.com`) and verify CDP/AIA with `certutil` and `pkiview.msc`.
- Duplicate a computer template, secure it to a group and auto-enroll servers through a GPO.
- Troubleshoot an expired/unreachable CRL and a template that is not offered.

## 2. Scenario

`corp.example.com` needs machine certificates for LDAPS on domain controllers, RDP and IIS, and
later for 802.1X. Security requires that the root key never touches the production network, that
revocation works for every client over HTTP, and that servers enroll and renew automatically
without helpdesk involvement.

## 3. Required Devices

| Device | Role | Suggested image | vCPU / RAM | Qty |
|---|---|---|---|---|
| DC01 | AD DS, DNS | Windows Server 2022/2025 Datacenter | 2 / 4 GB | 1 |
| CA-ROOT01 | Standalone root CA, **workgroup**, offline after setup | Windows Server 2022/2025 Standard (Server Core is fine) | 1 / 2 GB | 1 |
| CA-ISS01 | Enterprise issuing CA + IIS publication point | Windows Server 2022/2025 Standard | 2 / 4 GB | 1 |
| SRV01 | Domain member, auto-enrollment client | Windows Server 2022/2025 Standard | 2 / 2 GB | 1 |
| LAB-NET | Isolated virtual switch | Hyper-V private switch | — | 1 |

Transfer files between CA-ROOT01 and CA-ISS01 with a small VHDX (`E:\PKI-Transfer`) attached to one
VM at a time; this mimics removable media for an offline root. Connect CA-ROOT01's NIC only if you
prefer a temporary file copy, then disconnect it.

## 4. Topology

```mermaid
flowchart LR
    ROOT["CA-ROOT01 (workgroup, offline)<br/>10.0.100.30/24<br/>CORP-ROOT-CA"] -. "transfer VHDX:<br/>.req → .crt, root .crt/.crl" .- ISS["CA-ISS01<br/>10.0.100.31/24<br/>CORP-ISSUING-CA01<br/>IIS /CertEnroll"]
    ISS -- Ethernet --- NET(("LAB-NET<br/>VLAN 100<br/>10.0.100.0/24"))
    DC01["DC01<br/>10.0.100.10/24<br/>AD DS, DNS<br/>pki CNAME → ca-iss01"] -- Ethernet --- NET
    SRV01["SRV01<br/>10.0.100.20/24<br/>auto-enroll client"] -- Ethernet --- NET
    SRV01 -. "HTTP GET CRL/CRT<br/>http://pki.corp.example.com/CertEnroll/" .-> ISS
```

## 5. IP Addressing Table

| Device | Interface | IPv4 | DNS server | Notes |
|---|---|---|---|---|
| DC01 | Ethernet | 10.0.100.10/24 | 127.0.0.1 | `pki.corp.example.com` CNAME → `ca-iss01.corp.example.com` |
| CA-ROOT01 | Ethernet | 10.0.100.30/24 | none | Workgroup; NIC disconnected after setup |
| CA-ISS01 | Ethernet | 10.0.100.31/24 | 10.0.100.10 | Domain member |
| SRV01 | Ethernet | 10.0.100.20/24 | 10.0.100.10 | Domain member |

## 6. VLAN Table

| VLAN | Name | Subnet | Gateway | Members |
|---|---|---|---|---|
| 100 | SERVERS | 10.0.100.0/24 | 10.0.100.1 (reserved) | DC01, CA-ISS01, SRV01 (CA-ROOT01 only during transfer) |

## 7. Configuration Files

| Script | Run on | Purpose |
|---|---|---|
| [scripts/Install-LabRootCA.ps1](scripts/Install-LabRootCA.ps1) | CA-ROOT01 | CAPolicy.inf, standalone root, CRL/CDP/AIA, export root cert + CRL |
| [scripts/Install-LabIssuingCA.ps1](scripts/Install-LabIssuingCA.ps1) | CA-ISS01 | Phase *Request*: IIS, trust root, subordinate request. Phase *Complete*: install cert, CRL/CDP/AIA, publish templates |
| [scripts/Test-LabPkiHealth.ps1](scripts/Test-LabPkiHealth.ps1) | SRV01 | CRL freshness over HTTP and `certutil -verify -urlfetch` of enrolled certificates |

Machine-readable topology: [lab.yaml](lab.yaml). The `CAPolicy.inf` contents are embedded in the
scripts and shown in the [module README](../../README.md).

## 8. Implementation Steps

**Task 1 — DNS for the publication point (DC01)**

```powershell
Add-DnsServerResourceRecordCName -ZoneName corp.example.com -Name pki -HostNameAlias ca-iss01.corp.example.com
```

**Task 2 — Root CA (CA-ROOT01, elevated)**

```powershell
.\Install-LabRootCA.ps1 -ExportPath E:\PKI-Transfer -WhatIf
.\Install-LabRootCA.ps1 -ExportPath E:\PKI-Transfer
certutil -getreg CA\CRLPeriodUnits         # 26
certutil -dump E:\PKI-Transfer\CORP-ROOT-CA.crl | Select-String NextUpdate
```

Detach the transfer VHDX and attach it to CA-ISS01.

**Task 3 — Issuing CA request (CA-ISS01, Enterprise Admin)**

```powershell
.\Install-LabIssuingCA.ps1 -Phase Request -TransferPath E:\PKI-Transfer
```

The script trusts the root in AD (`certutil -dspublish ... RootCA`) so every domain member receives
it in *Trusted Root Certification Authorities* through Group Policy refresh.

**Task 4 — Sign the request on the root (CA-ROOT01)**

```powershell
certreq -submit -config "CA-ROOT01\CORP-ROOT-CA" E:\PKI-Transfer\CA-ISS01.req E:\PKI-Transfer\CA-ISS01.crt
# Standalone CAs leave requests pending; note the RequestId printed above (for example 2)
certutil -resubmit 2
certreq -retrieve -config "CA-ROOT01\CORP-ROOT-CA" 2 E:\PKI-Transfer\CA-ISS01.crt
```

Shut down CA-ROOT01 afterwards. Set a calendar reminder to power it on and run `certutil -crl`
before the root CRL's *Next Update* (26 weeks).

**Task 5 — Complete the issuing CA (CA-ISS01)**

First create the template (Task 6), then:

```powershell
.\Install-LabIssuingCA.ps1 -Phase Complete -TransferPath E:\PKI-Transfer -Template CorpComputer
Get-CACrlDistributionPoint ; Get-CAAuthorityInformationAccess
```

**Task 6 — Duplicate and secure a computer template (CA-ISS01, `certtmpl.msc`)**

1. Duplicate **Computer** → *Compatibility*: CA = Windows Server 2016, recipient = Windows 10/Server 2016.
2. *General*: display name `CorpComputer`, validity 1 year, renewal 6 weeks, **Publish certificate in AD**.
3. *Cryptography*: Key Storage Provider, RSA 2048, SHA256.
4. *Subject Name*: Build from AD — DNS name (subject and SAN).
5. *Security*: remove *Domain Computers* Enroll; add `GG-PKI-Servers` with **Read, Enroll, Autoenroll**.
6. *Superseded Templates*: add **Computer** (replaces any older machine certs).

```powershell
New-ADGroup -Name GG-PKI-Servers -GroupScope Global -GroupCategory Security -Path 'OU=Groups,DC=corp,DC=example,DC=com'
Add-ADGroupMember -Identity GG-PKI-Servers -Members (Get-ADComputer SRV01)
```

**Task 7 — Auto-enrollment GPO (DC01)**

```powershell
New-GPO -Name 'PKI-AutoEnrollment-Computers' | New-GPLink -Target 'OU=Servers,DC=corp,DC=example,DC=com'
Set-GPRegistryValue -Name 'PKI-AutoEnrollment-Computers' -Key 'HKLM\Software\Policies\Microsoft\Cryptography\AutoEnrollment' -ValueName AEPolicy -Type DWord -Value 7
```

On SRV01: `Restart-Computer` (new group membership), then `gpupdate /force` and `certutil -pulse`.

**Task 8 — Health check (SRV01)**

```powershell
.\Test-LabPkiHealth.ps1 -CrlUrl 'http://pki.corp.example.com/CertEnroll/CORP-ROOT-CA.crl', 'http://pki.corp.example.com/CertEnroll/CORP-ISSUING-CA01.crl', 'http://pki.corp.example.com/CertEnroll/CORP-ISSUING-CA01+.crl'
```

## 9. Verification

| Command | Run on | What it proves |
|---|---|---|
| `certutil -cainfo type` | CA-ISS01 | *Enterprise Subordinate CA* |
| `pkiview.msc` | CA-ISS01 | Root and issuing CA certificates, AIA and CDP locations all **OK** |
| `Invoke-WebRequest http://pki.corp.example.com/CertEnroll/CORP-ISSUING-CA01+.crl -UseBasicParsing` | SRV01 | Delta CRL downloadable (double escaping works) |
| `Get-ChildItem Cert:\LocalMachine\Root \| Where-Object Subject -match 'CORP-ROOT-CA'` | SRV01 | Root distributed by AD |
| `Get-ChildItem Cert:\LocalMachine\My` | SRV01 | Certificate issued by CORP-ISSUING-CA01 with template CorpComputer |
| `certutil -verify -urlfetch <exported .cer>` | SRV01 | Chain to root, revocation checks succeed |
| `Test-LabPkiHealth.ps1` | SRV01 | All rows `OK` |

## 10. Expected Output

Representative output:

```text
PS C:\Labs> .\Test-LabPkiHealth.ps1 -CrlUrl ... | Format-Table -AutoSize

Check       Target                                                          Status Detail
-----       ------                                                          ------ ------
CRL         http://pki.corp.example.com/CertEnroll/CORP-ROOT-CA.crl         OK     NextUpdate 5/29/2027 11:02:00 AM (182 days)
CRL         http://pki.corp.example.com/CertEnroll/CORP-ISSUING-CA01.crl    OK     NextUpdate 12/5/2026 12:40:00 PM (7.0 days)
CRL         http://pki.corp.example.com/CertEnroll/CORP-ISSUING-CA01+.crl   OK     NextUpdate 11/29/2026 12:40:00 PM (1.0 days)
Certificate CN=SRV01.corp.example.com [5E1C...A9]                           OK     NotAfter 11/28/2027 12:55:10 PM
```

```text
C:\> certutil -verify -urlfetch C:\Temp\srv01.cer
...
  ----------------  Certificate AIA  ----------------
  Verified "Certificate (0)" Time: 0 ...
    [0.0] http://pki.corp.example.com/CertEnroll/ca-iss01.corp.example.com_CORP-ISSUING-CA01.crt
  ----------------  Certificate CDP  ----------------
  Verified "Base CRL (02)" Time: 0 ...
    [0.0] http://pki.corp.example.com/CertEnroll/CORP-ISSUING-CA01.crl
  Verified "Delta CRL (02)" Time: 0 ...
    [0.0.0] http://pki.corp.example.com/CertEnroll/CORP-ISSUING-CA01+.crl
...
Leaf certificate revocation check passed
CertUtil: -verify command completed successfully.
```

## 11. Troubleshooting Scenarios

**Fault A — Delta CRL blocked by IIS**

- *Break it:* on CA-ISS01 set `allowDoubleEscaping` back to `false` for the CertEnroll virtual directory.
- *Symptoms:* `Test-LabPkiHealth.ps1` shows `Error` for the `+.crl` URL; `certutil -verify -urlfetch`
  reports *Delta CRL ... ERROR_FILE_NOT_FOUND / 404*; `pkiview.msc` flags *Unable to download* on DeltaCRL Location #1.
- *Diagnose:* IIS log `C:\inetpub\logs\LogFiles\W3SVC1\` shows status `404 11` (double escape sequence denied).
- *Root cause:* IIS request filtering rejects the `+` in delta CRL file names.
- *Fix:* `Set-WebConfigurationProperty -PSPath 'IIS:\Sites\Default Web Site\CertEnroll' -Filter system.webServer/security/requestFiltering -Name allowDoubleEscaping -Value $true`.

**Fault B — Root CRL expired (issuing CA will not start)**

- *Break it:* in the lab, delete `CORP-ROOT-CA.crl` from `C:\PKI\CertEnroll` and from the local
  cache (`certutil -urlcache * delete`), then `Restart-Service certsvc` on CA-ISS01. (In reality this
  happens when nobody renews the root CRL for 26 weeks.)
- *Symptoms:* `certsvc` fails to start; System log event *CertificationAuthority 48*: *Revocation
  status for a certificate in the chain for CA certificate 0 cannot be verified because a server is
  currently unavailable. The revocation function was unable to check revocation because the
  revocation server was offline. 0x80092013*.
- *Diagnose:* `certutil -verify -urlfetch C:\Windows\System32\CertSrv\CertEnroll\ca-iss01.corp.example.com_CORP-ISSUING-CA01.crt`.
- *Root cause:* the issuing CA cannot obtain a valid CRL for its own certificate's issuer.
- *Fix:* power on CA-ROOT01, `certutil -crl`, copy the new CRL to `C:\PKI\CertEnroll`, `certutil -dspublish -f CORP-ROOT-CA.crl`, start `certsvc`.

**Fault C — Template not enrolled automatically**

- *Break it:* remove `GG-PKI-Servers` *Autoenroll* permission from `CorpComputer` (keep Enroll).
- *Symptoms:* after `certutil -pulse`, no new certificate in `Cert:\LocalMachine\My`; the template is
  visible in `certlm.msc` > *Request New Certificate* (manual enrollment still works).
- *Diagnose:* `Get-WinEvent -LogName 'Microsoft-Windows-CertificateServicesClient-AutoEnrollment/Operational' -MaxEvents 10`;
  `certutil -template CorpComputer` (inspect the ACL, *Allow Auto-Enroll* missing).
- *Fix:* grant *Autoenroll* again; remember that computer group membership changes need a reboot
  (or `klist -li 0x3e7 purge`) to update the computer's token.

## 12. Final Solution

CORP-ROOT-CA (offline, RSA 4096, 20 years, 26-week CRL) signs CORP-ISSUING-CA01 (enterprise,
10-year certificate, 1-week CRL + 1-day delta). Both CAs embed only HTTP CDP/AIA pointing to
`http://pki.corp.example.com/CertEnroll/`, served by IIS on CA-ISS01 with double escaping. The
`CorpComputer` v4 template is restricted to `GG-PKI-Servers` and supersedes *Computer*; the
`PKI-AutoEnrollment-Computers` GPO (AEPolicy 7) enrolls and renews servers automatically.
Scripts: [Install-LabRootCA.ps1](scripts/Install-LabRootCA.ps1) ·
[Install-LabIssuingCA.ps1](scripts/Install-LabIssuingCA.ps1) ·
[Test-LabPkiHealth.ps1](scripts/Test-LabPkiHealth.ps1).

## 13. Lessons Learned

- Decide CDP/AIA URLs before issuing the first certificate; they are frozen into every certificate.
- The root CRL is the most common PKI outage: track its *Next Update* like a certificate expiry.
- HTTP is the universal revocation transport; LDAP-only CDPs break non-domain and external clients.
- Templates are security objects: restrict enrollment, avoid *Supply in the request* for authentication EKUs.
- `certutil -verify -urlfetch` and `pkiview.msc` answer 90% of PKI questions.

> **ملاحظة:** سلطة الجذر المطفأة لا تعني أنها منسية؛ يجب تشغيلها دورياً لإصدار CRL جديد قبل انتهاء صلاحيته، وإلا ستتوقف سلطة الإصدار عن العمل.

## 14. Cleanup and Reset

Labs 05-03-02 and 05-03-03 **reuse this PKI**. Checkpoint DC01, CA-ROOT01, CA-ISS01 and SRV01 as `05-03-done`
and shut down CA-ROOT01 (it is an offline root) instead of cleaning up.

**Option A — revert checkpoints** (Hyper-V host): `Restore-VMSnapshot -VMName <VM> -Name 'pre-05-03' -Confirm:$false`
for all four VMs. A PKI is the one place where a partial cleanup is worse than none: revert or tear down.

**Option B — decommission the PKI cleanly** (in this order, documented in
<https://learn.microsoft.com/troubleshoot/windows-server/certificates-and-public-key-infrastructure-pki/decommission-enterprise-certification-authority-and-remove-objects>):

1. On SRV01 delete the issued certificate: `Get-ChildItem Cert:\LocalMachine\My | Where-Object Issuer -like '*CORP-ISSUING-CA01*' | Remove-Item`.
2. On DC01 remove the GPO and group: `Remove-GPO -Name 'PKI-AutoEnrollment-Computers'`; `Remove-ADGroup -Identity GG-PKI-Servers`.
3. On CA-ISS01 remove the template from the CA (`Remove-CATemplate -Name CorpComputer -Force`), then
   `Uninstall-AdcsCertificationAuthority -Force`, `Remove-WebVirtualDirectory -Site 'Default Web Site' -Name CertEnroll -Application '/'`
   and `Uninstall-WindowsFeature ADCS-Cert-Authority, Web-Server`.
4. As Enterprise Admin, delete the AD CS objects under
   `CN=Public Key Services,CN=Services,CN=Configuration,DC=corp,DC=example,DC=com` (pkiview.msc > *Manage AD Containers*),
   including the `CorpComputer` template; `pkiview.msc` should then show no enterprise CA.
5. Remove the DNS alias: `Remove-DnsServerResourceRecord -ZoneName corp.example.com -Name pki -RRType CName -Force`.
6. On CA-ROOT01 `Uninstall-AdcsCertificationAuthority -Force` and delete `C:\Windows\System32\CertSrv\CertEnroll` and the transfer media `E:\PKI-Transfer`.

**Option C — tear down.** Delete the VMs or the GNS3 project.
