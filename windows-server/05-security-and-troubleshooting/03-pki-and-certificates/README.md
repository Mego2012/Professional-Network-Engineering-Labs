# Module 05-03 — PKI and Certificates (AD CS)

**Scope:** Modern — Windows Server 2022/2025; AZ-802 skill area *Secure Windows Server on-premises and hybrid infrastructures* (certificate services for authentication and encryption; confirm on the official AZ-802 study guide); Legacy MCSA mapping: 70-742/70-740 (AD CS was a 70-742 objective).

> **Legacy vs modern.** **[Legacy]** SHA-1 signatures, 1024/2048-bit roots with 20-year validity
> and Windows 2003 (v1) templates are still found in old estates. **[Modern]** designs use SHA-256,
> RSA 4096 offline roots (or ECDSA P-384), v4 templates, strong certificate mapping (KB5014754,
> enforced by default since 2025) and HTTP-only CDP/AIA publication.

## Learning Objectives

- Explain public-key infrastructure building blocks: CA, certificate, chain of trust, revocation.
- Design a **two-tier hierarchy**: offline standalone root CA + online enterprise issuing CA.
- Write `CAPolicy.inf`, install CAs with `Install-AdcsCertificationAuthority` and set validity periods and CRL intervals.
- Configure **CRL distribution points (CDP)**, **Authority Information Access (AIA)** and an **OCSP** Online Responder.
- Duplicate and secure **certificate templates** and enable **auto-enrollment** through Group Policy.
- Diagnose chain and revocation problems with `certutil` and the PKI health tool (`pkiview.msc`).
- Recognise AD CS attack paths (ESC1-style misconfigured templates) and secure templates accordingly.

## Exam Mapping

| Track | Exam | Objective area | Coverage |
|---|---|---|---|
| **Modern** | AZ-802 | Manage certificates for Windows Server workloads and authentication (LDAPS, RDP, IIS, Wi-Fi/802.1X via NPS) | Hierarchy, templates, auto-enrollment, diagnostics |
| **Legacy** | 70-742 | Install and configure AD CS; manage certificates (templates, enrollment, revocation, key archival) | Full module |
| **Legacy** | 70-740 | Server certificates for IIS, Hyper-V Replica, Shielded VMs | Template usage |

## Key Concepts

### 1. Building blocks

| Term | Meaning |
|---|---|
| **Certificate** | X.509 v3 document binding a public key to a subject, signed by an issuer |
| **CA** | Signs certificates and revocation lists; trusted because its own certificate chains to a trusted root |
| **Root CA** | Self-signed; trust anchor placed in *Trusted Root Certification Authorities* |
| **Subordinate / issuing CA** | Certificate signed by a higher CA; issues to end entities |
| **CRL / delta CRL** | Signed list of revoked serial numbers; base CRL plus smaller deltas |
| **CDP** | Extension in each certificate telling clients where to download the issuer's CRL |
| **AIA** | Extension telling clients where to download the issuer's certificate (chain building) and the OCSP URL |
| **OCSP** | Online per-certificate status responder (RFC 6960) |
| **EKU** | Extended Key Usage: Client Authentication, Server Authentication, Smart Card Logon, etc. |

### 2. Two-tier hierarchy

```mermaid
flowchart TB
    ROOT["CA-ROOT01 — Offline standalone root CA<br/>Workgroup, powered off<br/>Validity 20 y, CRL every 26 weeks"]
    ISS["CA-ISS01 — Enterprise issuing CA<br/>Domain member corp.example.com<br/>Validity 10 y, CRL 1 week, delta 1 day"]
    WEB["pki.corp.example.com (IIS)<br/>http://pki.corp.example.com/CertEnroll/"]
    OCSP["Online Responder<br/>http://ocsp.corp.example.com/ocsp"]
    ROOT -- "signs sub CA cert (manual request .req → .crt)" --> ISS
    ISS -- "issues via templates" --> EE["End entities<br/>computers, users, web servers, DCs"]
    ROOT -. "root CRL + cert copied manually" .-> WEB
    ISS -- "publishes CRL/delta CRL" --> WEB
    ISS -- "OCSP signing cert" --> OCSP
    EE -. "CDP / AIA lookups (HTTP)" .-> WEB
    EE -. "OCSP queries" .-> OCSP
```

| Decision | Root CA | Issuing CA |
|---|---|---|
| Type | **Standalone** (no AD dependency) | **Enterprise** (templates, AD integration, auto-enrollment) |
| Domain membership | Workgroup, offline | Domain member, online, Tier 0 asset |
| Key | RSA 4096 SHA-256, ideally in an HSM | RSA 2048/4096 SHA-256 |
| Validity | 20 years | 10 years (half of root) |
| CRL period | 26–52 weeks (root must be powered on to renew it) | 1 week base, 1 day delta |
| Templates | None | Duplicated v4 templates |

Why two tiers? The root private key — the anchor of all trust — stays offline. If the issuing CA
is compromised, revoke it at the root and build a new one without redistributing a new root.
Three tiers (policy CA) are rarely justified outside regulated industries.

### 3. CAPolicy.inf

Read by setup **before** the CA certificate is created; it controls the CA's own certificate.

```ini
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
```

On the issuing CA use `RenewalValidityPeriodUnits=10`, `LoadDefaultTemplates=0` (publish only what
you need) and omit CRL settings (configured with `certutil -setreg` afterwards). The OID above is an
example; a real organisation registers its own private enterprise number arc.

### 4. CDP and AIA design

Root and issuing CA certificates are embedded with CDP/AIA URLs **at issuance**; fix them before
issuing anything or you will have to reissue.

- Use **HTTP** locations reachable by every client (internal and, if needed, external). Avoid LDAP
  locations for non-domain clients; avoid `file://`.
- Publish the CRL to a local folder/share that IIS serves (`C:\CertEnroll` → `http://pki.corp.example.com/CertEnroll/`).
- IIS must allow **double escaping** (`allowDoubleEscaping=true`) because delta CRL names contain `+`.
- Root CA CDP/AIA point to the same web server; copy the root's `.crl` and `.crt` there manually and
  renew the root CRL before it expires (calendar reminder!).

| certutil variable | Meaning |
|---|---|
| `%1` / `<ServerDNSName>` | CA host DNS name |
| `%3` / `<CaName>` | CA common name |
| `%4` / `<CertificateName>` | Renewal suffix, e.g. `(1)` |
| `%8` / `<CRLNameSuffix>` | CRL renewal suffix |
| `%9` / `<DeltaCRLAllowed>` | `+` for delta CRL |

### 5. Templates and enrollment

**Enterprise CAs** issue from templates stored in AD (`CN=Certificate Templates,CN=Public Key
Services,CN=Services,CN=Configuration,...`). Never edit built-in templates; **duplicate** them
(choose *Windows Server 2016 / Windows 10* compatibility → v4 template).

| Setting | Recommendation |
|---|---|
| Subject name | *Build from AD information* for users/computers; *Supply in the request* only for web servers, with **CA manager approval** |
| Security | Grant *Enroll* + *Autoenroll* to specific groups (e.g. `GG-PKI-WebServers`), remove from Domain Users where not required |
| Cryptography | KSP, RSA 2048+, SHA-256; private key non-exportable unless needed |
| Superseded templates | List old templates so auto-enrollment replaces their certs |
| Publish | `Add-CATemplate -Name WebServer2026` on the issuing CA |

**Auto-enrollment GPO** (user and/or computer): *Public Key Policies > Certificate Services Client –
Auto-Enrollment* = **Enabled**, tick *Renew expired certificates...* and *Update certificates that
use certificate templates*. Clients enroll at Group Policy refresh (`certutil -pulse` triggers it).

**Template attack surface (ESC1 and friends):** a template that allows *Supply in the request*,
carries *Client Authentication* EKU and is enrollable by low-privileged users lets anyone request
a certificate as a Domain Admin. Mitigations: manager approval, restricted enrollment rights, the
`szOID_NTDS_CA_SECURITY_EXT` SID extension and **strong certificate mapping** enforcement on DCs.

### 6. Revocation checking

Windows chain engine checks, in order of preference, a cached CRL/OCSP response, OCSP (from AIA),
then CRL (from CDP). If revocation status is **unknown** (URL unreachable, CRL expired), most
applications fail closed — e.g. smart-card logon, IIS client certificates, 802.1X EAP-TLS.

Online Responder: install `ADCS-Online-Cert`, publish the *OCSP Response Signing* template,
configure a revocation configuration (`ocsp.msc`) and add the OCSP URL to the issuing CA AIA.

## Configuration Reference

```powershell
# --- Root CA (standalone, workgroup) ---------------------------------------
Install-WindowsFeature ADCS-Cert-Authority -IncludeManagementTools
Install-AdcsCertificationAuthority -CAType StandaloneRootCA -CACommonName 'CORP-ROOT-CA' `
    -KeyLength 4096 -HashAlgorithmName SHA256 -CryptoProviderName 'RSA#Microsoft Software Key Storage Provider' `
    -ValidityPeriod Years -ValidityPeriodUnits 20 -Force
certutil -setreg CA\DSConfigDN "CN=Configuration,DC=corp,DC=example,DC=com"
certutil -setreg CA\ValidityPeriodUnits 10
certutil -setreg CA\ValidityPeriod "Years"
certutil -setreg CA\CRLPeriodUnits 26
certutil -setreg CA\CRLPeriod "Weeks"
certutil -setreg CA\CRLOverlapPeriodUnits 2
certutil -setreg CA\CRLOverlapPeriod "Weeks"
certutil -setreg CA\AuditFilter 127

# --- Issuing CA (enterprise) ----------------------------------------------
Install-WindowsFeature ADCS-Cert-Authority, ADCS-Web-Enrollment -IncludeManagementTools
Install-AdcsCertificationAuthority -CAType EnterpriseSubordinateCA -CACommonName 'CORP-ISSUING-CA01' `
    -KeyLength 4096 -HashAlgorithmName SHA256 -OutputCertRequestFile C:\PKI\CA-ISS01.req -Force
certutil -installcert C:\PKI\CA-ISS01.crt          # after the root signs the request
certutil -setreg CA\CRLPeriodUnits 1 ; certutil -setreg CA\CRLPeriod "Weeks"
certutil -setreg CA\CRLDeltaPeriodUnits 1 ; certutil -setreg CA\CRLDeltaPeriod "Days"
Restart-Service certsvc ; certutil -crl

# --- Templates and auto-enrollment ------------------------------------------
Add-CATemplate -Name 'CorpComputer' -Force
Get-CATemplate
Set-GPRegistryValue -Name 'PKI-AutoEnrollment' -Key 'HKLM\Software\Policies\Microsoft\Cryptography\AutoEnrollment' -ValueName AEPolicy -Type DWord -Value 7
```

`AEPolicy = 7` enables auto-enrollment with *renew/update* and *update certificates that use templates*
(bit flags 0x1 + 0x2 + 0x4). The same value under `HKCU` (User Configuration) covers user certificates.

## Verification Commands

| Command | What it proves |
|---|---|
| `certutil -cainfo` / `certutil -getreg CA\CRLPeriodUnits` | CA type, name and registry settings |
| `certutil -verify -urlfetch C:\Temp\web.cer` | Full chain built, every CDP/AIA/OCSP URL fetched with status |
| `certutil -URL C:\Temp\web.cer` | GUI *URL Retrieval Tool* for interactive CDP/AIA/OCSP testing |
| `pkiview.msc` (Enterprise PKI) | Health of every CA cert, CRL, delta CRL, AIA and CDP location |
| `certutil -dump C:\inetpub\wwwroot\CertEnroll\CORP-ISSUING-CA01.crl` | CRL *Next Update* and revoked serials |
| `certutil -pulse` then `Get-ChildItem Cert:\LocalMachine\My` | Auto-enrollment ran and issued a certificate |
| `certutil -template` / `Get-CATemplate` | Templates available / published |
| `certutil -view -restrict "Disposition=20" -out "RequestID,RequesterName,CertificateTemplate"` | Issued certificates in the CA database |
| `certutil -dsPublish -f root.crt RootCA` | Publishes the root to AD (`Trusted Root` on all domain members) |
| `Get-WinEvent -LogName 'Microsoft-Windows-CertificateServicesClient-AutoEnrollment/Operational' -MaxEvents 20` | Client-side enrollment results |

## Troubleshooting

| Symptom | Likely cause | Diagnose | Fix |
|---|---|---|---|
| `The revocation function was unable to check revocation because the revocation server was offline` (0x80092013) | CDP URL unreachable or CRL expired | `certutil -verify -urlfetch`; `pkiview.msc` shows *Expired* | Publish fresh CRL (`certutil -crl`), copy root CRL, fix IIS/DNS |
| Delta CRL download 404 | IIS request filtering blocks `+` | IIS log 404.11 | `allowDoubleEscaping=true` on the CertEnroll virtual directory |
| Issuing CA service will not start | Root CRL expired, so its own chain fails revocation | System log CertificationAuthority event 48/100 | Power on root, `certutil -crl`, copy CRL; long root CRL period |
| Template not offered in MMC / auto-enroll does nothing | Not published, no *Enroll/Autoenroll* permission, GPO not applied, computer not rebooted after group change | `certutil -template`; AutoEnrollment event 13/6 | Publish template, fix ACL, `gpupdate`, `certutil -pulse` |
| Certificate shows *Windows does not have enough information to verify* | AIA missing/unreachable, intermediate not installed | `certutil -verify` → *Missing issuer* | Fix AIA URL; publish CA cert to IIS and AD (`certutil -dspublish`) |
| Request pending | Template requires CA manager approval | `certutil -view -restrict "Disposition=9"` | `certutil -resubmit <RequestID>` after review |
| Smart card / certificate logon fails after updates | Strong mapping enforcement, cert without SID extension | DC System log Kdcsvc event 39/40/41 | Reissue certificates from an updated CA; explicit mappings |

## Knowledge Check

**Q1.** Why is the root CA normally a standalone CA and not an enterprise CA?

<details><summary>Answer</summary>

It must stay offline, so it cannot depend on AD (an enterprise CA must be a domain member and online for templates). A standalone root in a workgroup can be powered off and stored securely.

</details>

**Q2.** When is `CAPolicy.inf` read, and give two settings it controls.

<details><summary>Answer</summary>

During CA installation and CA certificate renewal, before the CA certificate is created. It controls e.g. renewal key length and validity, CRL period of the CA, policy statements and `LoadDefaultTemplates`.

</details>

**Q3.** What is the difference between the CDP and AIA extensions?

<details><summary>Answer</summary>

CDP tells clients where to download the issuer's CRL (revocation). AIA tells clients where to download the issuer's certificate (chain building) and, optionally, the OCSP responder URL.

</details>

**Q4.** Why must CDP/AIA URLs be correct before the issuing CA issues certificates?

<details><summary>Answer</summary>

They are written into every certificate at issuance. Changing them later only affects new certificates; existing ones keep pointing to the old locations.

</details>

**Q5.** Which IIS setting is required to serve delta CRLs, and why?

<details><summary>Answer</summary>

`allowDoubleEscaping=true` (request filtering) — delta CRL file names contain a `+` character, which IIS blocks by default (404.11).

</details>

**Q6.** What makes a certificate template dangerous in an ESC1-style attack?

<details><summary>Answer</summary>

Subject *supplied in the request* + an authentication EKU (Client Authentication / Smart Card Logon / Any Purpose) + enrollment allowed for low-privileged users and no manager approval: a user can request a certificate for any identity, including a Domain Admin.

</details>

**Q7.** Which command shows every URL a client tries while validating a certificate?

<details><summary>Answer</summary>

`certutil -verify -urlfetch <file.cer>` (or the interactive `certutil -URL <file.cer>`).

</details>

**Q8.** Which GPO setting enables certificate auto-enrollment, and how do you trigger it immediately on a client?

<details><summary>Answer</summary>

*Public Key Policies > Certificate Services Client – Auto-Enrollment* = Enabled (with renew and update options; registry `AEPolicy = 7`). Trigger with `gpupdate /force` and `certutil -pulse`.

</details>

**Q9.** The issuing CA service fails to start one morning. Root CA has been powered off for a year. What is the likely cause?

<details><summary>Answer</summary>

The root CA's CRL has expired. The issuing CA cannot verify revocation of its own certificate and refuses to start. Power on the root, publish a new CRL and copy it to the CDP location.

</details>

## Labs

| Lab | Level | Purpose | Time |
|---|---|---|---|
| [win-lab-05-03-two-tier-pki](labs/win-lab-05-03-two-tier-pki/README.md) | Fundamentals | Build an offline root and enterprise issuing CA, HTTP CDP/AIA, a computer template and auto-enrollment | 180 min |
| [win-lab-05-03-02-service-certificates-ldaps-smb-quic](labs/win-lab-05-03-02-service-certificates-ldaps-smb-quic/README.md) | Intermediate | SAN certificates with certreq for HTTPS, LDAPS with LDAP signing/channel binding, SMB over QUIC on Windows Server 2025 | 180 min |
| [win-lab-05-03-03-pki-outage-recovery](labs/win-lab-05-03-03-pki-outage-recovery/README.md) | Advanced | CA backup, then recover a layered outage: sub-CA on hold, expired CRL, broken AIA; PKI runbook | 180 min |

### References

- AD CS overview: <https://learn.microsoft.com/windows-server/identity/ad-cs/active-directory-certificate-services-overview>
- CAPolicy.inf syntax: <https://learn.microsoft.com/windows-server/networking/core-network-guide/cncg/server-certs/prepare-the-capolicy-inf-file>
- Install-AdcsCertificationAuthority: <https://learn.microsoft.com/powershell/module/adcsdeployment/install-adcscertificationauthority>
- certutil: <https://learn.microsoft.com/windows-server/administration/windows-commands/certutil>
- KB5014754 certificate-based authentication changes: <https://support.microsoft.com/topic/kb5014754-certificate-based-authentication-changes-on-windows-domain-controllers-ad2c23b0-15d8-4340-a468-4d4f3b188f16>
- RFC 5280 (X.509 PKI profile): <https://www.rfc-editor.org/rfc/rfc5280> · RFC 6960 (OCSP): <https://www.rfc-editor.org/rfc/rfc6960>

## ملخص بالعربية

البنية التحتية للمفاتيح العامة (PKI) تربط المفتاح العام بهوية عبر شهادة X.509 موقّعة من سلطة شهادات
(CA). التصميم الموصى به في Windows هو هرم من مستويين: سلطة جذر مستقلة (Standalone Root CA) تبقى
مطفأة وخارج المجال لحماية المفتاح الأهم، وسلطة إصدار مؤسسية (Enterprise Issuing CA) عضو في المجال
تُصدر الشهادات عبر القوالب (Templates) وتدعم التسجيل التلقائي (Auto-enrollment) بواسطة Group Policy.

ملف CAPolicy.inf يُقرأ قبل إنشاء شهادة الـ CA ويحدد مدة الصلاحية وطول المفتاح وعدم تحميل القوالب
الافتراضية. امتدادا CDP وAIA يحددان أماكن تنزيل قائمة الإبطال (CRL) وشهادة المُصدِر، ويجب ضبطهما على
عناوين HTTP صحيحة قبل إصدار أي شهادة لأنهما يُكتبان داخل كل شهادة. يمكن إضافة OCSP للتحقق الفوري.

يجب نسخ القوالب الافتراضية بدلاً من تعديلها، وتقييد صلاحيات Enroll وAutoenroll، والحذر من القوالب
التي تسمح بإدخال اسم الموضوع مع EKU للمصادقة (هجوم ESC1). لأغراض التشخيص نستخدم
`certutil -verify -urlfetch` و`pkiview.msc`، وأشهر عطل هو انتهاء صلاحية CRL الخاص بالجذر مما يمنع
تشغيل سلطة الإصدار، لذلك يجب تجديده دورياً.
