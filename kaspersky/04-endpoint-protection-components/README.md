# Module 04 — Kaspersky Endpoint Security for Windows Protection Components

**Scope:** Modern — Kaspersky Endpoint Security (KES) for Windows 12.x managed from KSC 15.1. Component names follow the KES 12 help; older versions (11.x) use partly different names. Facts checked 2026-12-03.

KES for Windows is not one scanner but a set of components that each watch a
different attack surface: files, web traffic, mail, network packets, process
behaviour, exploitation techniques, scripts (AMSI), application privileges,
devices and data at rest. Knowing what each component does — and which
license includes it — is the basis for a sound policy and for troubleshooting
"KES blocked my application" tickets. Management of these features from KSC
needs a **licensed KES** (a trial license is enough for the lab).

## Learning Objectives

- Describe the purpose of each KES for Windows protection and control component and the attack it addresses.
- Map components to typical license tiers and know when to say "check your license".
- Configure the core threat-protection components and the Firewall in a KSC policy.
- Use Application Control, Device Control and Web Control in a least-privilege way, starting in test mode.
- Explain Adaptive Anomaly Control's learning (smart) mode and why it matters.
- Plan Full Disk Encryption (FDE) and File Level Encryption (FLE), including recovery.
- Test detections safely with the EICAR and AMSI test strings.

## Exam Mapping

No public exam code. These topics map to the endpoint protection and control
chapters of Kaspersky's official KES/KSC training
(<https://www.kaspersky.com/enterprise-security/training>).

| Training area | This module |
|---|---|
| Threat protection components | Key Concepts — Threat protection |
| Security controls | Key Concepts — Security controls |
| Data encryption | Key Concepts — Encryption |

## Key Concepts

### Component map

```mermaid
flowchart LR
    subgraph TP["Threat protection"]
        FTP["File Threat Protection"]
        WTP["Web Threat Protection"]
        MTP["Mail Threat Protection"]
        NTP["Network Threat Protection"]
        FW["Firewall"]
        BD["Behavior Detection"]
        EP["Exploit Prevention"]
        RE["Remediation Engine"]
        AMSI["AMSI Protection"]
        HIPS["Host Intrusion Prevention"]
    end
    subgraph SC["Security controls"]
        AC["Application Control"]
        DC["Device Control"]
        WC["Web Control"]
        AAC["Adaptive Anomaly Control"]
    end
    subgraph DE["Data encryption"]
        FDE["Full Disk Encryption"]
        FLE["File Level Encryption"]
    end
    KSN["Kaspersky Security Network<br/>(cloud reputation)"] -.-> TP
    BD -- "detects malicious activity" --> RE
```

### Threat protection

| Component | What it protects | Notes for administrators |
|---|---|---|
| **File Threat Protection** | Files on access (open, run, save) on local and network drives | Core real-time scanner; uses signatures, heuristics and KSN reputation. Most performance tickets end here — use narrow exclusions (Module 03). |
| **Web Threat Protection** | HTTP/HTTPS traffic: malicious scripts and downloads, phishing URLs | HTTPS inspection requires encrypted-connection scanning with a KES root certificate trusted by browsers; exclude domains that use certificate pinning. |
| **Mail Threat Protection** | Incoming/outgoing mail (POP3, SMTP, IMAP, and an Outlook extension) | Attachment filter can rename/delete risky types. |
| **Network Threat Protection** | Inbound network attacks (port scans, exploit traffic, network floods) | Can block the attacking host for a period; also includes protection against MAC spoofing and some lateral-movement patterns (version-dependent). |
| **Firewall** | Packet rules and application network rules, per network type (public/local/trusted) | Replaces Windows Defender Firewall management for the device while active; plan rules for management traffic (Network Agent, RDP from admin subnets). |
| **Behavior Detection** | Process activity patterns (for example, ransomware-like mass file encryption, suspicious script behaviour) | Works with Remediation Engine to roll back changes. Includes shared-folder protection against external encryption. |
| **Exploit Prevention** | Exploitation techniques against common applications (memory abuse, process-hollowing patterns, LSASS memory access) | Can block or only report. |
| **Remediation Engine** | Rolls back actions of malware detected by Behavior Detection and other components | Needs history of process actions; works only while the component is on. |
| **AMSI Protection** | Scripts and content submitted through Microsoft's Antimalware Scan Interface (PowerShell, VBScript, JScript, Office VBA macros) | Catches fileless/obfuscated scripts that never touch disk as files. |
| **Host Intrusion Prevention (HIPS)** | Restricts applications by trust group (Trusted, Low Restricted, High Restricted, Untrusted): access to files, registry, devices, other processes | Also protects selected resources (for example, personal data folders) from untrusted apps. |
| **Kaspersky Security Network (KSN)** | Cloud reputation and faster detection | Global KSN or Private KSN (KSN Proxy on the Administration Server / on-premises KPSN product). Data sharing must match your privacy policy. |

### Security controls

| Control | Function | Safe rollout |
|---|---|---|
| **Application Control** | Allow-list or deny-list of applications by category (path, hash, certificate, KL categories), with *Test mode* to only log | Run an **Inventory** task, build categories, run in test mode, review *Applications that would be blocked* report, then enforce |
| **Device Control** | Access to device types (removable drives, printers, Bluetooth, mobile devices, etc.) and buses; trusted devices by ID/model; temporary access requests | Start with removable drives read-only for most users; trusted device list for approved encrypted USB sticks |
| **Web Control** | Category-based web filtering (and data-type rules), schedule, per user/group | Combine with Web Threat Protection; HTTPS inspection needed for full URL visibility |
| **Adaptive Anomaly Control** | Blocks actions that are atypical for the user/organisation (for example, Office spawning a script interpreter) using heuristic rules | Starts in **smart (learning) mode** that records which rules trigger normally, then blocks anomalies; review the *Adaptive Anomaly Control* report before enforcement |
| **BadUSB Attack Prevention** | Blocks USB devices that emulate keyboards until a code is entered | Combine with Device Control |

### Encryption

| Feature | What it does | Planning notes |
|---|---|---|
| **Full Disk Encryption (FDE)** — Kaspersky Disk Encryption technology or **BitLocker management** | Encrypts whole volumes; Kaspersky FDE uses its own pre-boot authentication agent; BitLocker mode manages Windows BitLocker (TPM, PIN) from KSC | Recovery keys/data are stored in KSC — **back up the Administration Server** (Module 06) or you lose recovery data. Test pre-boot on your hardware first. |
| **File Level Encryption (FLE)** | Encrypts files/folders/file types, optionally removable drives (portable mode) | Access rules per application; plan sharing across devices. |
| Encrypted removable drives | Encrypt USB media | Combine with Device Control trusted devices |

Encryption features are **not available in every country** due to export
regulations and are typically part of the higher license tiers.

### License tiers (typical)

Kaspersky has reorganised its business portfolio several times (Kaspersky
Endpoint Security for Business *Select* / *Advanced*, Kaspersky Total Security
for Business, and the newer **Kaspersky Next** family such as EDR Foundations,
EDR Optimum and XDR Expert). Exact feature-to-tier mapping changes — always
**check your license** in KSC (*Administration Server → Kaspersky licenses →
license properties → functionality*).

| Feature | Typically included in |
|---|---|
| File/Web/Mail/Network Threat Protection, Firewall, Behavior Detection, Exploit Prevention, Remediation Engine, AMSI, HIPS | Entry business tiers |
| Application, Device, Web Control | Entry business tiers in most bundles (check your license) |
| Adaptive Anomaly Control | Higher tiers (check your license) |
| FDE / FLE / BitLocker management | Higher tiers; availability depends on country |
| Vulnerability and patch management (Module 05) | Higher tiers (check your license) |
| EDR / XDR features | Separate EDR/XDR products or Kaspersky Next tiers |

## Configuration Reference

| Policy section (KES 12 plug-in) | Lab setting |
|---|---|
| Advanced Threat Protection → KSN | Use KSN, extended mode per privacy policy; KSN Proxy on KSC01 |
| Essential Threat Protection → File Threat Protection | On 🔒, security level recommended, action *disinfect, delete if fails* |
| Essential Threat Protection → Web Threat Protection | On 🔒; encrypted connections scanning enabled |
| Essential Threat Protection → Firewall | On 🔒; allow Network Agent outbound TCP 13000 to 10.0.100.20; RDP inbound only from 10.0.100.0/24 |
| Advanced Threat Protection → Behavior Detection, Exploit Prevention, Remediation Engine | On 🔒; action *block* |
| Essential Threat Protection → AMSI Protection | On 🔒 |
| Security Controls → Device Control | Removable drives: read-only for `Domain Users`, full for `GG-USB-Approved` |
| Security Controls → Application Control | Test mode; deny-list category `Remote admin tools (unapproved)` |
| Security Controls → Adaptive Anomaly Control | On; smart mode |

Section names differ slightly between KES versions and between the
Administration Console and Web Console plug-ins.

### Safe test strings

| Test | How | Expected |
|---|---|---|
| EICAR | Create a text file with the standard 68-byte EICAR test string | File Threat Protection detects `EICAR-Test-File`; event in KSC |
| AMSI | Evaluate Microsoft's documented AMSI test sample string in PowerShell | AMSI provider (KES) blocks the script content |
| Web | Visit the EICAR download page or KES test pages over HTTP/HTTPS | Web Threat Protection blocks |

The lab script [New-KesDetectionTest.ps1](labs/ksc-lab-04-01-kes-protection-components/scripts/New-KesDetectionTest.ps1) automates the first two.

## Verification Commands

| Where | Command / view | Proves |
|---|---|---|
| Client | `.\Get-KesProtectionStatus.ps1` (lab) | KES service, Security Center registration, Defender passive, device-control state of removable disks |
| Client | `.\New-KesDetectionTest.ps1` | EICAR and AMSI detections fire |
| Console | *Monitoring → Events → Recent events / Critical* | Detection events reach KSC |
| Console | Device → *Protection* status | Real-time protection running, databases up to date |
| Console | Reports → *Threat report*, *Application Control report*, *Adaptive Anomaly Control report* | Component activity |
| Client | `Get-MpComputerStatus \| Select-Object AMRunningMode` | Microsoft Defender in *Passive* or disabled mode when KES is active |

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| Line-of-business app broken after policy | Application Control enforced without test mode; HIPS put app in a restricted group; Exploit Prevention | Check events for the blocking component, add a narrow rule or trusted app |
| HTTPS sites show certificate errors | Encrypted-connection scanning; certificate not trusted by the browser (e.g. Firefox own store) | Enable trust in Firefox via policy, or exclude the domain |
| Network Agent loses connection after Firewall enabled | Firewall packet rules block outbound 13000 / inbound UDP 15000 | Add explicit rules in the policy |
| Device Control blocks approved USB | Device not in the trusted list (ID vs model rule) | Add by device ID or model; prefer encrypted approved devices |
| Encryption not offered in policy | License tier or regional build without encryption | Check license functionality and distribution |
| EICAR not detected | File Threat Protection off, path excluded, scan on-execute only | Check policy and exclusions |

## Knowledge Check

**Q1.** Which component would stop a malicious PowerShell script that is downloaded and executed in memory without being written to disk?

<details><summary>Answer</summary>

AMSI Protection (via Microsoft's Antimalware Scan Interface), supported by Behavior Detection.

</details>

**Q2.** What do Behavior Detection and Remediation Engine do together against ransomware?

<details><summary>Answer</summary>

Behavior Detection recognises the encryption pattern and stops the process; Remediation Engine rolls back the changes the malicious process made.

</details>

**Q3.** Why must Application Control be run in test mode first?

<details><summary>Answer</summary>

To see what would be blocked without breaking business applications; the report of would-be-blocked launches drives category corrections before enforcement.

</details>

**Q4.** What is the risk of enabling Full Disk Encryption without a tested Administration Server backup?

<details><summary>Answer</summary>

Recovery data for encrypted devices is stored in KSC. If the server is lost without a backup, locked-out devices cannot be recovered.

</details>

**Q5.** Adaptive Anomaly Control is enabled but blocks nothing for the first weeks. Why is this expected?

<details><summary>Answer</summary>

It starts in smart (learning) mode, recording which rules trigger in normal work before blocking anomalies.

</details>

**Q6.** What does HIPS use to decide what an application may access?

<details><summary>Answer</summary>

Trust groups (Trusted, Low Restricted, High Restricted, Untrusted), assigned from reputation/signature, each with rights to files, registry, devices and processes.

</details>

**Q7.** After enabling KES Firewall, agents disconnect. What did the policy miss?

<details><summary>Answer</summary>

Rules allowing Network Agent traffic (outbound TCP 13000 to the server, and inbound UDP 15000 from the server if used).

</details>

**Q8.** Where do you check whether your license includes encryption or Adaptive Anomaly Control?

<details><summary>Answer</summary>

In KSC license properties (functionality list) and the license certificate; tiers and regional builds differ.

</details>

**Q9.** What is the difference between Web Threat Protection and Web Control?

<details><summary>Answer</summary>

Web Threat Protection blocks malicious content and phishing; Web Control enforces acceptable-use rules by category and schedule, regardless of whether the content is malicious.

</details>

## Labs

| Lab | Level | Description |
|---|---|---|
| [ksc-lab-04-01-kes-protection-components](labs/ksc-lab-04-01-kes-protection-components/README.md) | Fundamentals | Configure threat protection, Firewall, AMSI, Device Control, Application Control (test mode) and Adaptive Anomaly Control in a KES policy; test with EICAR/AMSI strings and a USB disk; fix a firewall and an application-control fault |
| [ksc-lab-04-02-web-device-app-control-rollout](labs/ksc-lab-04-02-web-device-app-control-rollout/README.md) | Intermediate | Production rollout of security controls: Web Control URL rules against a lab site, a Firewall application rule for curl.exe, Device Control trusted devices and temporary access, Application Control allow-list from a reference device |
| [ksc-lab-04-03-encryption-and-detection-response](labs/ksc-lab-04-03-encryption-and-detection-response/README.md) | Advanced | KES-managed BitLocker with TPM + PIN and a recovery drill through KSC, then a false-positive incident with triage, hash-scoped exclusion and restore from Backup; faults: no TPM, conflicting GPO, over-broad exclusion |

Previous: [Module 03](../03-policies-tasks-and-profiles/README.md) · Next: [Module 05 — Updates, Vulnerabilities and Patches](../05-updates-vulnerabilities-and-patches/README.md).

### References

- Kaspersky Endpoint Security for Windows help (components, licensing): <https://support.kaspersky.com/KESWin/>
- Kaspersky Security Center 15.1 help: <https://support.kaspersky.com/KSC/15.1/en-US/>
- EICAR anti-malware test file: <https://www.eicar.org/download-anti-malware-testfile/>
- Antimalware Scan Interface (AMSI): <https://learn.microsoft.com/windows/win32/amsi/antimalware-scan-interface-portal>

## ملخص بالعربية

يتكون **Kaspersky Endpoint Security for Windows** من مكونات متعددة: حماية الملفات File Threat Protection
عند الفتح والتشغيل، وحماية الويب والبريد، وحماية الشبكة من الهجمات، والجدار الناري، و**Behavior Detection**
الذي يكشف السلوك الخبيث مثل التشفير الجماعي للملفات مع **Remediation Engine** الذي يعيد التغييرات،
و**Exploit Prevention** ضد تقنيات الاستغلال، و**AMSI Protection** لفحص السكربتات في الذاكرة، و**HIPS** الذي
يقيّد التطبيقات حسب مجموعات الثقة.

ضوابط الأمان تشمل **Application Control** (نبدأ بوضع الاختبار)، و**Device Control** للتحكم في USB والأجهزة،
و**Web Control** لتصفية المواقع حسب الفئة، و**Adaptive Anomaly Control** الذي يتعلم السلوك الطبيعي أولاً ثم
يمنع الشاذ. التشفير يشمل **FDE** للقرص كاملاً (أو إدارة BitLocker) و**FLE** للملفات، ومفاتيح الاسترداد
محفوظة في KSC لذا النسخ الاحتياطي للخادم ضروري.

توزيع الميزات على مستويات الترخيص يتغير (Select و Advanced وعائلة Kaspersky Next)، لذا نتحقق دائماً من
خصائص الترخيص في KSC، والتشفير غير متاح في كل الدول. نختبر الحماية بأمان بملف **EICAR** ونص اختبار AMSI.
